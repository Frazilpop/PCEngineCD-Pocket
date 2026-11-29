#ifndef CUE_H
#define CUE_H

// CDD command
#define CD_COMM_TESTUNIT			0x00
#define CD_COMM_REQUESTSENSE		0x03
#define CD_COMM_READ6				0x08
#define CD_COMM_MODESELECT6			0x15
#define CD_COMM_SAPSP				0xD8
#define CD_COMM_SAPEP				0xD9
#define CD_COMM_PAUSE				0xDA
#define CD_COMM_READSUBQ			0xDD
#define CD_COMM_GETDIRINFO			0xDE

#define CD_STATE_IDLE				0
#define CD_STATE_NODISC				1
#define CD_STATE_READ				2
#define CD_STATE_PLAY				3
#define CD_STATE_PAUSE				4

#define CD_STATUS_GOOD				0
#define CD_STATUS_CHECK_COND		1
#define CD_STATUS_CONDITION_MET		2
#define CD_STATUS_BUSY				4
#define CD_STATUS_INTERMEDIATE		8

#define SENSEKEY_NO_SENSE			0x0
#define SENSEKEY_NOT_READY			0x2
#define SENSEKEY_MEDIUM_ERROR		0x3
#define SENSEKEY_HARDWARE_ERROR		0x4
#define SENSEKEY_ILLEGAL_REQUEST	0x5
#define SENSEKEY_UNIT_ATTENTION		0x6
#define SENSEKEY_ABORTED_COMMAND	0xB

#define NSE_NO_DISC					0x0B
#define NSE_TRAY_OPEN				0x0D
#define NSE_SEEK_ERROR				0x15
#define NSE_HEADER_READ_ERROR		0x16
#define NSE_NOT_AUDIO_TRACK			0x1C
#define NSE_NOT_DATA_TRACK			0x1D
#define NSE_INVALID_COMMAND			0x20
#define NSE_INVALID_ADDRESS			0x21
#define NSE_INVALID_PARAMETER		0x22
#define NSE_END_OF_VOLUME			0x25
#define NSE_INVALID_REQUEST_IN_CDB	0x27
#define NSE_DISC_CHANGED			0x28
#define NSE_AUDIO_NOT_PLAYING		0x2C

#define CD_CDDAMODE_SILENT			0x00
#define CD_CDDAMODE_LOOP			0x01
#define CD_CDDAMODE_INTERRUPT		0x02
#define CD_CDDAMODE_NORMAL			0x03

// #include <stdlib.h>
#include <string.h>
// #include <inttypes.h>
#include <stdio.h>
#include "timer.h"
#include "spi.h"
#include "riscprintf.h"
#include "apf.h"
#include "fileio.h"
#include "osd_menu.h"

// uint8_t error_osd_displaying;



typedef int (*SendDataFunc) (uint8_t* buf, int len, uint8_t index);

typedef struct
{
	uint8_t key;
	uint8_t asc;
	uint8_t ascq;
	uint8_t fru;
} sense_t;

typedef struct
{
	int dataslot = 0;
	int first = 0;	// the lowest disc address the file has: below it is a PREGAP
	int size = 0;
	int offset = 0;
	int pregap = 0;
	int start = 0;
	int end = 0;
	int type = 0;
	int sector_size = 0;
	char name[128];
} cd_track_t;

typedef struct
{
	int end=0; // Total size of CD rom
	int last=0; // last track number
	char cue_name[128];
	cd_track_t tracks[100];	// 99, and the address after the last, as MiSTer's
	int GetTrackByLBA(int lba)
	{
		int i = 0;
		while ((this->tracks[i].end <= lba) && (i < this->last)) i++;
		return i;
	}
} toc_t;

typedef struct
{
	uint8_t m;
	uint8_t s;
	uint8_t f;
} msf_t;

// A save state (app/state.h): the drive's state but its TOC, which comes with the disc
typedef struct
{
	uint32_t latency, audiodelay;
	uint8_t state, isData, CDDAMode, region;
	int loaded, has_status;
	bool data_req, can_read_next, tray_open, disc_changed, fast_seek, int_pend, subq_pend;
	int index, current_track, lba, cnt, scanOffset, audioLength, audioOffset, CDDAStart, CDDAEnd, CDDAFirst;
	sense_t sense;
	uint16_t stat, cue_slot;
	uint8_t comm[14];
	int chd_hunknum;
	int sub_first, sub_count, sub_last_lba;	// the subcode's cache, read again on a load
	uint8_t sub_tx[96];
} cue_state_t;

// The disc a session starts with is the first slot, and the Pocket names the save after
// whatever file the first slot holds at quit. So a disc chosen with the game running comes
// through a slot of its own: choosing it through the first slot sent the console's memory
// out under the new disc's name, over that disc's own save.
#define CUE_SLOT_FIRST 100
#define CUE_SLOT_OTHER 103

class cue_t
{
public:
	uint32_t latency;
	uint32_t audiodelay;
	uint8_t state;
	uint8_t isData;
	int loaded;
	SendDataFunc SendData;
	int has_status;
	bool data_req;
	bool can_read_next;
	int tracks_read;
	bool tray_open;		// the console is told there's no disc
	bool disc_changed;	// its next command that needs a disc is told once that it changed

	cue_t();
	uint16_t Load(int dataslot);
	void SetCueSlot(uint16_t slot);	// which slot the next Load reads the CUE through
	void SetCuePath(const char *path);	// a save state's: the next Load's CUE is this path, not the slot's own name
	void CuePath(char *to, int size);	// the loaded CUE's path, folder and name
	void Unload();
	void Reset();
	void OpenTray();
	void CloseTray();
	void Update();
	bool NextSeek(const char **name, uint32_t *pos, uint32_t *size);	// the next Update's first read of a track, if it makes one
	bool SubcodeReady();	// the next Update's subcode from the .sub in the cache, or its read started
	void CommandExec();
	uint16_t GetStatus();
	int SetCommand(uint8_t* buf);
	void PendStatus(uint16_t status);
	void SendStatus(uint16_t status);
	void SendDataRequest();
	void SetRegion(uint8_t rgn);
	void SetFastSeek(bool fast);
	int TrackCount() { return tracks_read; }	// what the last load read, for the error box: Unload clears the TOC
	void SaveState(cue_state_t *s);
	void LoadState(const cue_state_t *s);
	uint32_t DiscId();	// the TOC's tracks, summed: which disc this is
	int CurrentLBA() { return lba; }

private:
	toc_t toc;
	int index;
	int current_track;
	int lba;
	int cnt;
	int scanOffset;
	int audioLength;
	int audioOffset;
	int CDDAStart;
	int CDDAEnd;
	int CDDAFirst;
	uint8_t CDDAMode;
	sense_t sense;
	uint8_t region;
	bool fast_seek;
	bool int_pend;
	bool subq_pend;
	uint8_t *chd_hunkbuf;
	int chd_hunknum;

	uint16_t stat;
	uint8_t comm[14];

	// uint8_t sec_buf[2352 + 2];

	uint16_t LoadCUE(int dataslot);
	void EndTrack(int i);
	uint32_t FilePos(int i, int lba);
	void ForgetSubcode();
	void OpenSubcode(const char *cue_name);
	bool SubcodeFromFile(int lba, uint8_t *subc);
	bool SubcodeMissing(int lba);
	void SubcodeFill(int lba);
	void ReadSubcode();
	void SendSubcode();
	int SectorSend(uint8_t* header);
	void ReadData();
	void ReadCDDA();
	void LBAToMSF(int lba, msf_t* msf);
	void MSFToLBA(int* lba, msf_t* msf);
	void MSFToLBA(int* lba, uint8_t m, uint8_t s, uint8_t f);
	int GetTrackByLBA(int lba, toc_t* toc);
	void CommandError(uint8_t key,	uint8_t asc, uint8_t ascq, uint8_t fru);
};

#define MAKE_STATUS(s,m)				 ((uint16_t)((((m)&0xFF) << 8) | ((s)&0xFF)))

#define BCD(v)				 ((uint8_t)((((v)/10) << 4) | ((v)%10)))
#define U8(v)				 ((uint8_t)(((((v)&0xF0) >> 4) * 10) + ((v)&0x0F)))

#define CD_SCAN_SPEED 30

//pcecdd.cpp
extern cue_t cue;
extern bool bios_us;
extern bool hucard;
bool pcecd_hucard_detect();
void pcecd_bios_common();	// the system card from common, when the core's folder has none
void core_set_syscard_load(bool on);	// CORE_OUTPUT[6], over that read (core.cpp; the simulation's drive.cpp)


void pcecd_poll();
void pcecd_set_image(int dataslot, int size); // Done
int pcecd_send_data(uint8_t* buf, int len, uint8_t index); // Need to work on
void pcecd_reset(); // done
int pcecd_using_cd(); // done
void pcecd_change_disc();

#endif
