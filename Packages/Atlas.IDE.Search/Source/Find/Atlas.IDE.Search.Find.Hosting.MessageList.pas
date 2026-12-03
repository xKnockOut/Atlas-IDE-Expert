unit Atlas.IDE.Search.Find.Hosting.MessageList;

// Reiter „Atlas-Suche“ im Fenster Meldungen (#878): eine eigene
// Meldungsgruppe mit einer Kopfzeile (Suchtext, Modus, Datei, Bereich,
// Anzahl) und je Treffer einer Zeile mit Datei, Zeile, Spalte und
// Zeilentext; Doppelklick springt hin (Werkzeugmeldung der IDE). Jede neue
// Liste ersetzt die vorige. Ist search.resultsInMessages aus, verschwindet
// der Reiter (Clear). Suche über Dateien (#893): Start mit der Kopfzeile,
// dann je Datei AddFile, sobald sie durchsucht ist, zuletzt AddTitle mit der
// Zusammenfassung. Nach Routine gruppiert (#2286, ByRoutine): je Routine eine
// Kopfzeile „Name · Anzahl“ (Doppelklick springt zur Routine), die Treffer
// darunter als Kindmeldungen; Treffer außerhalb jeder Routine stehen unter
// „Unit-Ebene“. Nur im Hauptthread.

interface

uses
  ToolsAPI,
  Atlas.IDE.Search.Find.Contract;


type
  TAtlasIdeSearchMessages = class
  public
    /// <summary>Gruppe neu füllen und zeigen. ATotal: Anzahl aller Treffer (AEntries ist gekappt).</summary>
    class procedure Show(const AFileName, ATitle: string; const AEntries: TArray<TAtlasSearchEntry>;
      ATotal: Integer); overload; static;
    /// <summary>Wie Show, die Treffer nach Routine gruppiert (AGroups statt AEntries).</summary>
    class procedure Show(const AFileName, ATitle: string; const AGroups: TArray<TAtlasSearchRoutineGroup>;
      ATotal: Integer); overload; static;
    /// <summary>Nach Routine gruppieren? Liest search.resultsByRoutine.</summary>
    class function ByRoutine: Boolean; static;
    /// <summary>Gruppe leeren, Kopfzeile schreiben und zeigen (Suche über Dateien).</summary>
    class procedure Start(const ATitle: string); static;
    /// <summary>Treffer einer Datei anhängen.</summary>
    class procedure AddFile(const AFileName: string; const AEntries: TArray<TAtlasSearchEntry>); overload; static;
    /// <summary>Wie AddFile, die Treffer nach Routine gruppiert.</summary>
    class procedure AddFile(const AFileName: string; const AGroups: TArray<TAtlasSearchRoutineGroup>); overload;
      static;
    /// <summary>Eigene Meldung anhängen (Treffer in Formulardateien, #2291).</summary>
    class procedure AddCustom(const AMessage: IOTACustomMessage); static;
    /// <summary>Zeile ohne Ort anhängen (Zusammenfassung, übersprungene Dateien).</summary>
    class procedure AddTitle(const AText: string); static;
    /// <summary>Reiter entfernen.</summary>
    class procedure Clear; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Search.Find.Hosting.Texts;

function Group(const AMessages: IOTAMessageServices; ACreate: Boolean): IOTAMessageGroup;
var
  mName: string;
begin
  mName := TAtlasFindStrings.Text(TAtlasFindTextId.SearchGroup);
  Result := AMessages.GetGroup(mName);
  if (Result = nil) and ACreate then
  begin
    Result := AMessages.AddMessageGroup(mName);
  end;
end;

/// <summary>Anzahl aller Treffer in den Gruppen.</summary>
function EntryCount(const AGroups: TArray<TAtlasSearchRoutineGroup>): Integer;
var
  mGroup: TAtlasSearchRoutineGroup;
begin
  Result := 0;
  for mGroup in AGroups do
  begin
    Inc(Result, Length(mGroup.Entries));
  end;
end;

/// <summary>Gruppen anhängen: je Gruppe eine Kopfzeile, darunter ihre Treffer als Kindmeldungen.</summary>
procedure AddGroups(const AMessages: IOTAMessageServices; const ATarget: IOTAMessageGroup;
  const AFileName: string; const AGroups: TArray<TAtlasSearchRoutineGroup>);
var
  mGroup: TAtlasSearchRoutineGroup;
  mEntry: TAtlasSearchEntry;
  mPrefix: string;
  mHeadRef, mChildRef: Pointer;
begin
  mPrefix := TAtlasFindStrings.Text(TAtlasFindTextId.SearchGroup);
  for mGroup in AGroups do
  begin
    mHeadRef := nil;
    AMessages.AddToolMessage(AFileName, TAtlasFindStrings.RoutineHead(mGroup.Caption, Length(mGroup.Entries)),
      mPrefix, mGroup.HeadLine, mGroup.HeadColumn, nil, mHeadRef, ATarget);
    for mEntry in mGroup.Entries do
    begin
      mChildRef := nil;
      AMessages.AddToolMessage(AFileName, mEntry.Text, mPrefix, mEntry.Line, mEntry.Column, mHeadRef, mChildRef,
        ATarget);
    end;
  end;
end;

{ TAtlasIdeSearchMessages }

class function TAtlasIdeSearchMessages.ByRoutine: Boolean;
begin
  Result := TAtlasSettings.Current.SearchResultsByRoutine;
end;

class procedure TAtlasIdeSearchMessages.Show(const AFileName, ATitle: string;
  const AGroups: TArray<TAtlasSearchRoutineGroup>; ATotal: Integer);
var
  mMessages: IOTAMessageServices;
  mTarget: IOTAMessageGroup;
  mShown: Integer;
begin
  if not Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    Exit;
  end;
  mTarget := Group(mMessages, True);
  if mTarget = nil then
  begin
    Exit;
  end;
  mMessages.ClearMessageGroup(mTarget);
  mMessages.AddTitleMessage(ATitle, mTarget);
  AddGroups(mMessages, mTarget, AFileName, AGroups);
  mShown := EntryCount(AGroups);
  if ATotal > mShown then
  begin
    mMessages.AddTitleMessage(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchListMore, [ATotal - mShown]), mTarget);
  end;
  mMessages.ShowMessageView(mTarget);
end;

class procedure TAtlasIdeSearchMessages.Show(const AFileName, ATitle: string;
  const AEntries: TArray<TAtlasSearchEntry>; ATotal: Integer);
var
  mMessages: IOTAMessageServices;
  mTarget: IOTAMessageGroup;
  mEntry: TAtlasSearchEntry;
  mPrefix: string;
  mLineRef: Pointer;
begin
  if not Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    Exit;
  end;
  mTarget := Group(mMessages, True);
  if mTarget = nil then
  begin
    Exit;
  end;
  mMessages.ClearMessageGroup(mTarget);
  mMessages.AddTitleMessage(ATitle, mTarget);
  mPrefix := TAtlasFindStrings.Text(TAtlasFindTextId.SearchGroup);
  for mEntry in AEntries do
  begin
    mMessages.AddToolMessage(AFileName, mEntry.Text, mPrefix, mEntry.Line, mEntry.Column, nil, mLineRef, mTarget);
  end;
  if ATotal > Length(AEntries) then
  begin
    mMessages.AddTitleMessage(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchListMore, [ATotal - Length(AEntries)]),
      mTarget);
  end;
  mMessages.ShowMessageView(mTarget);
end;

class procedure TAtlasIdeSearchMessages.Start(const ATitle: string);
var
  mMessages: IOTAMessageServices;
  mTarget: IOTAMessageGroup;
begin
  if not Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    Exit;
  end;
  mTarget := Group(mMessages, True);
  if mTarget = nil then
  begin
    Exit;
  end;
  mMessages.ClearMessageGroup(mTarget);
  mMessages.AddTitleMessage(ATitle, mTarget);
  mMessages.ShowMessageView(mTarget);
end;

class procedure TAtlasIdeSearchMessages.AddFile(const AFileName: string; const AEntries: TArray<TAtlasSearchEntry>);
var
  mMessages: IOTAMessageServices;
  mTarget: IOTAMessageGroup;
  mEntry: TAtlasSearchEntry;
  mPrefix: string;
  mLineRef: Pointer;
begin
  if not Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    Exit;
  end;
  mTarget := Group(mMessages, True);
  if mTarget = nil then
  begin
    Exit;
  end;
  mPrefix := TAtlasFindStrings.Text(TAtlasFindTextId.SearchGroup);
  for mEntry in AEntries do
  begin
    mMessages.AddToolMessage(AFileName, mEntry.Text, mPrefix, mEntry.Line, mEntry.Column, nil, mLineRef, mTarget);
  end;
end;

class procedure TAtlasIdeSearchMessages.AddFile(const AFileName: string;
  const AGroups: TArray<TAtlasSearchRoutineGroup>);
var
  mMessages: IOTAMessageServices;
  mTarget: IOTAMessageGroup;
begin
  if not Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    Exit;
  end;
  mTarget := Group(mMessages, True);
  if mTarget <> nil then
  begin
    AddGroups(mMessages, mTarget, AFileName, AGroups);
  end;
end;

class procedure TAtlasIdeSearchMessages.AddCustom(const AMessage: IOTACustomMessage);
var
  mMessages: IOTAMessageServices;
  mTarget: IOTAMessageGroup;
begin
  if not Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    Exit;
  end;
  mTarget := Group(mMessages, True);
  if mTarget <> nil then
  begin
    mMessages.AddCustomMessage(AMessage, mTarget);
  end;
end;

class procedure TAtlasIdeSearchMessages.AddTitle(const AText: string);
var
  mMessages: IOTAMessageServices;
  mTarget: IOTAMessageGroup;
begin
  if not Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    Exit;
  end;
  mTarget := Group(mMessages, True);
  if mTarget <> nil then
  begin
    mMessages.AddTitleMessage(AText, mTarget);
  end;
end;

class procedure TAtlasIdeSearchMessages.Clear;
var
  mMessages: IOTAMessageServices;
  mTarget: IOTAMessageGroup;
begin
  if not Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    Exit;
  end;
  mTarget := Group(mMessages, False);
  if mTarget <> nil then
  begin
    mMessages.RemoveMessageGroup(mTarget);
  end;
end;

end.
