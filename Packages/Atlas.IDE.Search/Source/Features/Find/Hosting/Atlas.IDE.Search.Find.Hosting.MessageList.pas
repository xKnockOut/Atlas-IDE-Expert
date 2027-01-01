/// <summary>Reiter „Atlas-Suche“ im Fenster Meldungen: Kopfzeile und je Treffer eine Zeile.</summary>
/// <remarks>
/// Reiter „Atlas-Suche“ im Fenster Meldungen (#878): eine eigene
/// Meldungsgruppe mit einer Kopfzeile (Suchtext, Modus, Datei, Bereich,
/// Anzahl) und je Treffer einer Zeile mit Datei, Zeile, Spalte und
/// Zeilentext; Doppelklick springt hin (Werkzeugmeldung der IDE). Jede neue
/// Liste ersetzt die vorige. Ist search.resultsInMessages aus, verschwindet
/// der Reiter (Clear). Suche über Dateien (#893): Start mit der Kopfzeile,
/// dann je Datei AddFile, sobald sie durchsucht ist, zuletzt AddTitle mit der
/// Zusammenfassung. Nach Routine gruppiert (#2286, ByRoutine): je Routine eine
/// Kopfzeile „Name · Anzahl“ (Doppelklick springt zur Routine), die Treffer
/// darunter als Kindmeldungen; Treffer außerhalb jeder Routine stehen unter
/// „Unit-Ebene“. Nur im Hauptthread.
/// Festhalten (#2292): Was in den Reiter „Atlas-Suche“ geht, schreibt FindKeptLists mit (Start und Show beginnen
/// eine neue Liste mit der letzten Suche). Into leitet alle Aufrufe in eine festgehaltene Gruppe um („Neu suchen“);
/// WriteList schreibt eine mitgeschriebene Liste in eine eigene Gruppe, RemoveGroup entfernt sie.</remarks>
unit Atlas.IDE.Search.Find.Hosting.MessageList;

interface

uses
  ToolsAPI,
  System.SysUtils,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Hosting.Session;

type
  /// <summary>Trefferlisten im Fenster Meldungen.</summary>
  TAtlasIdeSearchMessages = class
  private
    FSession: TAtlasIdeSearchSession;
    // Name der Gruppe, in die geschrieben wird; '' = Reiter „Atlas-Suche“ der aktuellen Suche.
    FTarget: string;
    /// <summary>Gruppe leeren und mit der Kopfzeile beginnen; im Reiter der aktuellen Suche beginnt eine neue
    /// mitgeschriebene Liste.</summary>
    procedure Restart(const AMessages: IOTAMessageServices; const ATarget: IOTAMessageGroup; const ATitle: string);
    /// <summary>Wird gerade in den Reiter „Atlas-Suche“ geschrieben, während Listen festgehalten werden
    /// können?</summary>
    function Recording: Boolean;
  public
    /// <summary>Reiter für die Suche von ASession.</summary>
    constructor Create(ASession: TAtlasIdeSearchSession);
    /// <summary>Gruppe neu füllen und zeigen. ATotal: Anzahl aller Treffer (AEntries ist gekappt).</summary>
    procedure Show(const AFileName, ATitle: string; const AEntries: TArray<TAtlasSearchEntry>; ATotal: Integer);
      overload;
    /// <summary>Wie Show, die Treffer nach Routine gruppiert (AGroups statt AEntries).</summary>
    procedure Show(const AFileName, ATitle: string; const AGroups: TArray<TAtlasSearchRoutineGroup>; ATotal: Integer);
      overload;
    /// <summary>Nach Routine gruppieren? Liest search.resultsByRoutine.</summary>
    class function ByRoutine: Boolean; static;
    /// <summary>Gruppe leeren, Kopfzeile schreiben und zeigen (Suche über Dateien).</summary>
    procedure Start(const ATitle: string);
    /// <summary>Treffer einer Datei anhängen.</summary>
    procedure AddFile(const AFileName: string; const AEntries: TArray<TAtlasSearchEntry>); overload;
    /// <summary>Wie AddFile, die Treffer nach Routine gruppiert.</summary>
    procedure AddFile(const AFileName: string; const AGroups: TArray<TAtlasSearchRoutineGroup>); overload;
    /// <summary>Eigene Meldung anhängen (Treffer in Formulardateien, #2291); mitgeschrieben wird ALine (eine
    /// festgehaltene Liste zeigt sie als Text).</summary>
    procedure AddCustom(const AMessage: IOTACustomMessage; const ALine: TAtlasSearchListLine);
    /// <summary>Zeile ohne Ort anhängen (Zusammenfassung, übersprungene Dateien).</summary>
    procedure AddTitle(const AText: string);
    /// <summary>Reiter entfernen.</summary>
    class procedure Clear; static;
    /// <summary>AProc schreibt in die Gruppe AGroup statt in den Reiter „Atlas-Suche“ (#2292, „Neu suchen“);
    /// nichts davon wird mitgeschrieben.</summary>
    procedure Into(const AGroup: string; const AProc: TProc);
    /// <summary>Gruppe AGroup mit den Zeilen ALines füllen und zeigen (#2292, „Festhalten“).</summary>
    class procedure WriteList(const AGroup: string; const ALines: TArray<TAtlasSearchListLine>); static;
    /// <summary>Gruppe AGroup entfernen, falls es sie gibt.</summary>
    procedure RemoveGroup(const AGroup: string);
  end;

implementation

uses
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.ExitWatch,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Search.Find.Hosting.FormHitMessage,
  Atlas.IDE.Search.Find.Hosting.Services,
  Atlas.IDE.Search.Find.Hosting.Settings,
  Atlas.IDE.Search.Find.Hosting.Texts;

type
  /// <summary>Geschriebene Trefferzeile: Verweis der IDE (Eltern für Kindmeldungen) und Index in der
  /// mitgeschriebenen Liste (-1 ohne).</summary>
  THitLineRef = record
    Ref: Pointer;
    Index: Integer;
  end;

function GroupNamed(const AMessages: IOTAMessageServices; const AName: string; ACreate: Boolean): IOTAMessageGroup;
begin
  Result := AMessages.GetGroup(AName);
  if (Result = nil) and ACreate then
  begin
    Result := AMessages.AddMessageGroup(AName);
  end;
end;

function Group(const AMessages: IOTAMessageServices; const ATarget: string; ACreate: Boolean): IOTAMessageGroup;
var
  mName: string;
begin
  mName := ATarget;
  if mName = '' then
  begin
    mName := TAtlasFindStrings.Text(TAtlasFindTextId.SearchGroup);
  end;
  Result := GroupNamed(AMessages, mName, ACreate);
end;

/// <summary>Meldungsdienst und Gruppe; False ohne einen von beiden.</summary>
function Target(const ATarget: string; ACreate: Boolean; out AMessages: IOTAMessageServices;
  out AGroup: IOTAMessageGroup): Boolean;
begin
  AGroup := nil;
  Result := Supports(BorlandIDEServices, IOTAMessageServices, AMessages);
  if Result then
  begin
    AGroup := Group(AMessages, ATarget, ACreate);
    Result := AGroup <> nil;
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

/// <summary>Titelzeile schreiben und, wenn ARecord, mitschreiben.</summary>
procedure AddTitleLine(const AMessages: IOTAMessageServices; const ATarget: IOTAMessageGroup;
  const AText: string; ARecord: Boolean);
begin
  AMessages.AddTitleMessage(AText, ATarget);
  if ARecord then
  begin
    FindKeptLists.AddCurrent(TAtlasSearchListLine.Title(AText));
  end;
end;

/// <summary>Trefferzeile unter AParentRef schreiben; mit ARecord auch in die mitgeschriebene Liste. Treffer in
/// einer Formulardatei als eigene Meldung ohne Eltern: Die IDE öffnet eine .dfm/.fmx aus einer Werkzeugmeldung
/// nicht.</summary>
function AddHitLine(const AMessages: IOTAMessageServices; const ATarget: IOTAMessageGroup;
  const ALine: TAtlasSearchListLine; AParentRef: Pointer; ARecord: Boolean): THitLineRef;
begin
  Result.Ref := nil;
  if TAtlasIdeFiles.IsFormFile(ALine.FileName) then
  begin
    AMessages.AddCustomMessage(TAtlasSearchFormHitMessage.Create(ALine.FileName, ALine.Line, ALine.Column,
      TAtlasSearchFormHitMessage.Caption(ALine.FileName, ALine.Line, ALine.Text)) as IOTACustomMessage, ATarget);
  end
  else
  begin
    AMessages.AddToolMessage(ALine.FileName, ALine.Text, TAtlasFindStrings.Text(TAtlasFindTextId.SearchGroup),
      ALine.Line, ALine.Column, AParentRef, Result.Ref, ATarget);
  end;
  Result.Index := -1;
  if ARecord then
  begin
    Result.Index := FindKeptLists.AddCurrent(ALine);
  end;
end;

procedure AddEntries(const AMessages: IOTAMessageServices; const ATarget: IOTAMessageGroup;
  const AFileName: string; const AEntries: TArray<TAtlasSearchEntry>; ARecord: Boolean);
var
  mEntry: TAtlasSearchEntry;
begin
  for mEntry in AEntries do
  begin
    AddHitLine(AMessages, ATarget, TAtlasSearchListLine.Hit(AFileName, mEntry.Text, mEntry.Line, mEntry.Column, -1),
      nil, ARecord);
  end;
end;

/// <summary>Gruppen anhängen: je Gruppe eine Kopfzeile, darunter ihre Treffer als Kindmeldungen.</summary>
procedure AddGroups(const AMessages: IOTAMessageServices; const ATarget: IOTAMessageGroup;
  const AFileName: string; const AGroups: TArray<TAtlasSearchRoutineGroup>; ARecord: Boolean);
var
  mGroup: TAtlasSearchRoutineGroup;
  mEntry: TAtlasSearchEntry;
  mHead: THitLineRef;
begin
  for mGroup in AGroups do
  begin
    mHead := AddHitLine(AMessages, ATarget, TAtlasSearchListLine.Hit(AFileName,
      TAtlasFindStrings.RoutineHead(mGroup.Caption, Length(mGroup.Entries)), mGroup.HeadLine, mGroup.HeadColumn, -1),
      nil, ARecord);
    for mEntry in mGroup.Entries do
    begin
      AddHitLine(AMessages, ATarget, TAtlasSearchListLine.Hit(AFileName, mEntry.Text, mEntry.Line, mEntry.Column,
        mHead.Index), mHead.Ref, ARecord);
    end;
  end;
end;

{ TAtlasIdeSearchMessages }

constructor TAtlasIdeSearchMessages.Create(ASession: TAtlasIdeSearchSession);
begin
  inherited Create;
  FSession := ASession;
end;

procedure TAtlasIdeSearchMessages.Restart(const AMessages: IOTAMessageServices; const ATarget: IOTAMessageGroup;
  const ATitle: string);
begin
  AMessages.ClearMessageGroup(ATarget);
  if Recording then
  begin
    FindKeptLists.BeginCurrent(FSession.Last);
  end;
  AddTitleLine(AMessages, ATarget, ATitle, Recording);
end;

function TAtlasIdeSearchMessages.Recording: Boolean;
begin
  Result := (FTarget = '') and (FindKeptLists <> nil);
end;

class function TAtlasIdeSearchMessages.ByRoutine: Boolean;
begin
  Result := TAtlasFindSettings.Current.SearchResultsByRoutine;
end;

procedure TAtlasIdeSearchMessages.Show(const AFileName, ATitle: string; const AGroups: TArray<TAtlasSearchRoutineGroup>;
  ATotal: Integer);
var
  mMessages: IOTAMessageServices;
  mTarget: IOTAMessageGroup;
  mShown: Integer;
begin
  if not Target(FTarget, True, mMessages, mTarget) then
  begin
    Exit;
  end;
  Restart(mMessages, mTarget, ATitle);
  AddGroups(mMessages, mTarget, AFileName, AGroups, Recording);
  mShown := EntryCount(AGroups);
  if ATotal > mShown then
  begin
    AddTitleLine(mMessages, mTarget, TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchListMore, [ATotal - mShown]),
      Recording);
  end;
  mMessages.ShowMessageView(mTarget);
end;

procedure TAtlasIdeSearchMessages.Show(const AFileName, ATitle: string; const AEntries: TArray<TAtlasSearchEntry>;
  ATotal: Integer);
var
  mMessages: IOTAMessageServices;
  mTarget: IOTAMessageGroup;
begin
  if not Target(FTarget, True, mMessages, mTarget) then
  begin
    Exit;
  end;
  Restart(mMessages, mTarget, ATitle);
  AddEntries(mMessages, mTarget, AFileName, AEntries, Recording);
  if ATotal > Length(AEntries) then
  begin
    AddTitleLine(mMessages, mTarget, TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchListMore,
      [ATotal - Length(AEntries)]), Recording);
  end;
  mMessages.ShowMessageView(mTarget);
end;

procedure TAtlasIdeSearchMessages.Start(const ATitle: string);
var
  mMessages: IOTAMessageServices;
  mTarget: IOTAMessageGroup;
begin
  if not Target(FTarget, True, mMessages, mTarget) then
  begin
    Exit;
  end;
  Restart(mMessages, mTarget, ATitle);
  mMessages.ShowMessageView(mTarget);
end;

procedure TAtlasIdeSearchMessages.AddFile(const AFileName: string; const AEntries: TArray<TAtlasSearchEntry>);
var
  mMessages: IOTAMessageServices;
  mTarget: IOTAMessageGroup;
begin
  if Target(FTarget, True, mMessages, mTarget) then
  begin
    AddEntries(mMessages, mTarget, AFileName, AEntries, Recording);
  end;
end;

procedure TAtlasIdeSearchMessages.AddFile(const AFileName: string; const AGroups: TArray<TAtlasSearchRoutineGroup>);
var
  mMessages: IOTAMessageServices;
  mTarget: IOTAMessageGroup;
begin
  if Target(FTarget, True, mMessages, mTarget) then
  begin
    AddGroups(mMessages, mTarget, AFileName, AGroups, Recording);
  end;
end;

procedure TAtlasIdeSearchMessages.AddCustom(const AMessage: IOTACustomMessage; const ALine: TAtlasSearchListLine);
var
  mMessages: IOTAMessageServices;
  mTarget: IOTAMessageGroup;
begin
  if not Target(FTarget, True, mMessages, mTarget) then
  begin
    Exit;
  end;
  mMessages.AddCustomMessage(AMessage, mTarget);
  if Recording then
  begin
    FindKeptLists.AddCurrent(ALine);
  end;
end;

procedure TAtlasIdeSearchMessages.AddTitle(const AText: string);
var
  mMessages: IOTAMessageServices;
  mTarget: IOTAMessageGroup;
begin
  if Target(FTarget, True, mMessages, mTarget) then
  begin
    AddTitleLine(mMessages, mTarget, AText, Recording);
  end;
end;

class procedure TAtlasIdeSearchMessages.Clear;
var
  mMessages: IOTAMessageServices;
  mTarget: IOTAMessageGroup;
begin
  // Beim Beenden hat die IDE ihr Meldungsfenster schon abgebaut, bevor sie Atlas entlädt.
  if TAtlasExitWatch.Closing(Application.Terminated, Application.MainForm) then
  begin
    Exit;
  end;
  if Target('', False, mMessages, mTarget) then
  begin
    mMessages.RemoveMessageGroup(mTarget);
  end;
end;

procedure TAtlasIdeSearchMessages.Into(const AGroup: string; const AProc: TProc);
var
  mOld: string;
begin
  mOld := FTarget;
  FTarget := AGroup;
  try
    AProc();
  finally
    FTarget := mOld;
  end;
end;

class procedure TAtlasIdeSearchMessages.WriteList(const AGroup: string; const ALines: TArray<TAtlasSearchListLine>);
var
  mMessages: IOTAMessageServices;
  mTarget: IOTAMessageGroup;
  mRefs: TArray<Pointer>;
  mIndex: Integer;
  mParent: Pointer;
begin
  if (AGroup = '') or not Target(AGroup, True, mMessages, mTarget) then
  begin
    Exit;
  end;
  mMessages.ClearMessageGroup(mTarget);
  mRefs := nil;
  SetLength(mRefs, Length(ALines));
  for mIndex := 0 to High(ALines) do
  begin
    if ALines[mIndex].Kind = TAtlasSearchListLineKind.Title then
    begin
      AddTitleLine(mMessages, mTarget, ALines[mIndex].Text, False);
      Continue;
    end;
    mParent := nil;
    if (ALines[mIndex].Parent >= 0) and (ALines[mIndex].Parent < mIndex) then
    begin
      mParent := mRefs[ALines[mIndex].Parent];
    end;
    mRefs[mIndex] := AddHitLine(mMessages, mTarget, ALines[mIndex], mParent, False).Ref;
  end;
  mMessages.ShowMessageView(mTarget);
end;

procedure TAtlasIdeSearchMessages.RemoveGroup(const AGroup: string);
var
  mMessages: IOTAMessageServices;
  mTarget: IOTAMessageGroup;
begin
  if (AGroup <> '') and Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    mTarget := GroupNamed(mMessages, AGroup, False);
    if mTarget <> nil then
    begin
      mMessages.RemoveMessageGroup(mTarget);
    end;
  end;
end;

end.
