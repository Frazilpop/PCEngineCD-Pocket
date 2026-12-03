// The Core Settings word and what reaches the chips: ../../app/core_settings.h, with each
// setting's bit read from the interact.json that goes on the card.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <fstream>
#include <sstream>
#include <string>
#include "../../app/core_settings.h"

static int bad;
static void is(uint32_t got, uint32_t want, const char *what)
{
	if (got != want) { printf("WRONG %s: 0x%x, wanted 0x%x\n", what, got, want); bad = 1; }
}

// The "value" of the line called name
static uint32_t menu_value(const std::string &json, const char *name)
{
	size_t at = json.find(std::string("\"") + name + "\"");
	if (at == std::string::npos) { printf("WRONG no line called %s\n", name); bad = 1; return 0; }
	at = json.find("\"value\"", at);
	return at == std::string::npos ? 0 : strtoul(json.c_str() + json.find(':', at) + 1, 0, 0);
}

int main()
{
	std::ifstream f("../../../../dist/Cores/frazilpop.PCEngineCD/interact.json");
	std::stringstream s;
	s << f.rdbuf();
	std::string json = s.str();
	if (json.empty()) { puts("WRONG interact.json not read"); return 1; }

	// US Console left the menu on 16 Nov 2026: the region comes from the system card. Its bit
	// stays the firmware's, and no other line may set it.
	if (json.find("\"US Console\"") != std::string::npos) { puts("WRONG US Console is back in the menu"); bad = 1; }
	if (json.find("\"0xfffffffe\"") != std::string::npos) { puts("WRONG a line sets US Console's bit"); bad = 1; }
	is(menu_value(json, "Arcade System"), SETTING_ARCADE, "Arcade System's bit");
	is(menu_value(json, "Fast CD Seek"), SETTING_FAST_SEEK, "Fast CD Seek's bit");
	is(menu_value(json, "Memory Base 128"), SETTING_MB128, "Memory Base 128's bit");

	// The Pocket shows only so many Core Settings lines: interact.json's, and one for each slot in
	// data.json with bit 0 of its parameters (user-reloadable). With 18 the last, CD Debug, was
	// out of sight (19 Nov 2026, 17 shown), so the menu was held to 16; Overscan made it 17
	// (29 Nov 2026), the most the Pocket was seen to show, with CD Debug still the last.
	{
		std::ifstream d("../../../../dist/Cores/frazilpop.PCEngineCD/data.json");
		std::stringstream ds;
		ds << d.rdbuf();
		std::string data = ds.str();
		if (data.empty()) { puts("WRONG data.json not read"); bad = 1; }
		int lines = 0;
		for (size_t at = 0; (at = json.find("\"id\"", at)) != std::string::npos; at++) lines++;
		for (size_t at = 0; (at = data.find("\"parameters\"", at)) != std::string::npos; at++) {
			size_t v = data.find_first_not_of(" \t:\"", data.find(':', at));
			if (strtoul(data.c_str() + v, 0, 0) & 1) lines++;
		}
		if (lines > 17) { printf("WRONG %d lines in Core Settings, more than 17\n", lines); bad = 1; }
	}
	if (json.find("\"CD Debug\"") == std::string::npos) { puts("WRONG CD Debug is out of the menu"); bad = 1; }
	else if (json.find("\"id\"", json.find("\"CD Debug\"")) != json.rfind("\"id\"")) { puts("WRONG CD Debug isn't the last line"); bad = 1; }
	// Overscan Hidden: core_top.v's overscan_enable, bit 0 of 0x200, a tick writing 1; off, 0, the
	// default and the register's power-on value
	{
		size_t at = json.find("\"Overscan Hidden\"");
		size_t end = at == std::string::npos ? at : json.find("}", at);
		std::string o = at == std::string::npos ? "" : json.substr(at, end - at);
		if (o.find("\"type\": \"check\"") == std::string::npos || o.find("\"0x00000200\"") == std::string::npos
		    || o.find("\"defaultval\": 0") == std::string::npos || o.find("\"value\": 1") == std::string::npos) {
			puts("WRONG Overscan Hidden isn't a tick at 0x200 bit 0, off by default, 1 when ticked"); bad = 1;
		}
	}

	// The Picture list (3 Dec 2026): Raw RGB Color's tick and Composite Blend in one line, as the
	// menu was full. core_top.v's 0x208: bit 0 raw_rgb_enable, bit 1 composite_blend; off, 0, the
	// default and both registers' power-on value. A new id, as Raw RGB Color's 68 was a tick.
	{
		if (json.find("\"Raw RGB Color\"") != std::string::npos) { puts("WRONG Raw RGB Color is a line of its own again"); bad = 1; }
		size_t at = json.find("\"Picture\"");
		size_t end = at == std::string::npos ? at : json.find("]", at);
		std::string o = at == std::string::npos ? "" : json.substr(at, end - at);
		if (o.find("\"type\": \"list\"") == std::string::npos || o.find("\"0x00000208\"") == std::string::npos
		    || o.find("\"defaultval\": 0") == std::string::npos || o.find("\"id\": 68,") != std::string::npos) {
			puts("WRONG Picture isn't a list at 0x208, off by default, with an id of its own"); bad = 1;
		}
		static const struct { const char *name; uint32_t value; } want[] = {
			{"Original", 0}, {"Composite Blend", 2}, {"Raw RGB", 1}, {"Raw RGB + Blend", 3}};
		size_t from = 0;	// in the order the Pocket lists them
		for (auto &w : want) {
			size_t n = o.find(std::string("\"") + w.name + "\"", from);
			if (n == std::string::npos) { printf("WRONG Picture has no option %s, in its place\n", w.name); bad = 1; continue; }
			size_t v = o.find("\"value\"", n);
			is(strtoul(o.c_str() + o.find(':', v) + 1, 0, 0), w.value, w.name);
			from = n + 1;
		}
	}

	is(core_output_bits(0), 0, "nothing set");
	is(core_output_bits(SETTING_MB128), OUTPUT_MB128, "Memory Base 128 alone reaches the chip");
	is(core_output_bits(SETTING_ARCADE), OUTPUT_ARCADE, "Arcade System alone reaches the chip");
	is(core_output_bits(SETTING_FAST_SEEK), 0, "Fast CD Seek isn't the MB128");
	is(core_output_bits(SETTING_US_CONSOLE), 0, "US Console isn't the chips'");
	is(core_output_bits(SETTING_ARCADE | SETTING_MB128), OUTPUT_ARCADE | OUTPUT_MB128, "both");
	is(core_output_bits(0xFFFFFFFF), OUTPUT_ARCADE | OUTPUT_MB128, "nothing else gets through");
	puts(bad ? "core_settings: FAILED" : "core_settings: all good");
	return bad;
}
