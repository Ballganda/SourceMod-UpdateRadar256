#pragma semicolon 1
#pragma newdecls required

#include <sourcemod>

#define PLUGIN_NAME    "UpdateRadar Fix"
#define PLUGIN_VERSION "2.0.0"

// The engine refuses a user message larger than this many bytes.
#define MESSAGE_LIMIT 255
// One radar entry: 8-bit player index, three 13-bit coordinates, 9-bit yaw = 56 bits.
#define ENTRY_BYTES 7
// 36 entries plus the 0 terminator byte = 253 bytes, under MESSAGE_LIMIT.
#define ENTRIES_PER_PART 36

int g_iData[MAXPLAYERS * ENTRY_BYTES];
int g_iEntries;
int g_iRecipients[MAXPLAYERS];
int g_iRecipientCount;
bool g_bReliable;
bool g_bPending;

public Plugin myinfo =
{
	name = PLUGIN_NAME,
	author = "GoD-Tony, Ballganda",
	description = "Splits oversized UpdateRadar user messages so large servers keep a working radar",
	version = PLUGIN_VERSION,
	url = "https://github.com/Ballganda/SourceMod-UpdateRadar256"
};

public void OnPluginStart()
{
	if (GetEngineVersion() != Engine_CSS)
	{
		SetFailState("This plugin supports Counter-Strike: Source only.");
	}

	CreateConVar("sm_updateradar256_version", PLUGIN_VERSION, PLUGIN_NAME, FCVAR_NOTIFY|FCVAR_DONTRECORD);
	HookUserMessage(GetUserMessageId("UpdateRadar"), Hook_UpdateRadar, true, Hook_UpdateRadarPost);
}

public Action Hook_UpdateRadar(UserMsg msg_id, BfRead msg, const int[] players, int playersNum, bool reliable, bool init)
{
	if (msg.BytesLeft <= MESSAGE_LIMIT)
	{
		return Plugin_Continue;
	}

	g_iEntries = 0;
	int index;
	while (g_iEntries < MAXPLAYERS && (index = msg.ReadByte()) != 0)
	{
		int base = g_iEntries * ENTRY_BYTES;
		g_iData[base] = index;
		for (int i = 1; i < ENTRY_BYTES; i++)
		{
			g_iData[base + i] = msg.ReadByte();
		}
		g_iEntries++;
	}

	g_iRecipientCount = playersNum;
	for (int i = 0; i < playersNum; i++)
	{
		g_iRecipients[i] = players[i];
	}
	g_bReliable = reliable;
	g_bPending = true;
	return Plugin_Handled;
}

public void Hook_UpdateRadarPost(UserMsg msg_id, bool sent)
{
	if (!g_bPending)
	{
		return;
	}
	g_bPending = false;

	for (int first = 0; first < g_iEntries; first += ENTRIES_PER_PART)
	{
		int last = first + ENTRIES_PER_PART;
		SendPart(first, last < g_iEntries ? last : g_iEntries);
	}
}

void SendPart(int first, int last)
{
	int flags = USERMSG_BLOCKHOOKS;
	if (g_bReliable)
	{
		flags |= USERMSG_RELIABLE;
	}

	BfWrite msg = UserMessageToBfWrite(StartMessage("UpdateRadar", g_iRecipients, g_iRecipientCount, flags));
	for (int i = first * ENTRY_BYTES; i < last * ENTRY_BYTES; i++)
	{
		msg.WriteByte(g_iData[i]);
	}
	msg.WriteByte(0);
	EndMessage();
}
