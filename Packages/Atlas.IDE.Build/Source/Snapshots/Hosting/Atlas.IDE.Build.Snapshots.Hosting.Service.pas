/// <summary>„Was hat den Build kaputt gemacht?“: Stand nach erfolgreichem Build merken lassen, nach einem Fehlschlag
/// die Änderungen melden und vergleichen.</summary>
/// <remarks>
/// „Was hat den Build kaputt gemacht?“ (#555): Nach jedem erfolgreichen Build des Benutzers lässt die Unit den Server
/// den Stand der Quelltexte des Projekts merken (atlas.server.buildSnapshots, nur Geändertes, die letzten
/// build.snapshots Stände). Scheitert ein Build, fragt sie den Server nach den seither geänderten Dateien, stellt die
/// mit Fehlern nach vorn und meldet sie in der Gruppe Atlas des Meldungsfensters; der Befehl bietet sie zur Auswahl
/// an und zeigt den Unterschied einer Datei zu ihrem Stand beim letzten erfolgreichen Build. Hintergrundläufe von
/// Atlas und Builds auf Anfrage eines Assistenten zählen nicht. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Snapshots.Hosting.Service;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Snapshots.Contract;

type
  TAtlasSnapshotService = class
  private
    FServices: TAtlasSnapshotServices;
    /// <summary>Dateien mit Fehlern des letzten gescheiterten Builds von FErrorProject.</summary>
    FErrors: TArray<string>;
    FErrorProject: string;
    /// <summary>Argumente von atlas.server.buildSnapshots für das Ziel ATarget, die Art AMode und die Datei
    /// AFile.</summary>
    function Arguments(const ATarget: TAtlasSnapshotTarget; const AMode: string; const AFile: string): string;
    /// <summary>Lässt den Server den Stand von ATarget merken.</summary>
    procedure Store(const ATarget: TAtlasSnapshotTarget);
    /// <summary>Liest die Antwort auf das Merken und meldet die Änderungen weiter.</summary>
    procedure StoreAnswered(const ATarget: TAtlasSnapshotTarget; ATime: TDateTime; const AAnswer: string);
    /// <summary>Meldet das Merken an den Dienst Stored, wenn es ihn gibt.</summary>
    procedure NotifyStored(const ATarget: TAtlasSnapshotTarget; ATime: TDateTime; AKnown: Boolean;
      const AChanges: TArray<TAtlasSnapshotChange>);
    /// <summary>Fragt den Server nach den Änderungen seit dem letzten erfolgreichen Build von ATarget; auf Befehl
    /// (AInteractive) meldet es einen fehlenden Server.</summary>
    procedure Query(const ATarget: TAtlasSnapshotTarget; AInteractive: Boolean);
    /// <summary>Liest die Antwort mit den Änderungen und meldet oder bietet sie an.</summary>
    procedure QueryAnswered(const ATarget: TAtlasSnapshotTarget; AInteractive: Boolean; const AAnswer: string);
    /// <summary>Meldet „keine Änderung“, bietet die Änderungen auf Befehl zur Auswahl an oder schreibt sie als
    /// Meldungen.</summary>
    procedure Report(const AChanges: TArray<TAtlasSnapshotChange>; AInteractive: Boolean;
      const ATarget: TAtlasSnapshotTarget; const ATime: string);
    /// <summary>Bietet die Änderungen im Hauptthread zur Auswahl an und vergleicht die gewählte Datei.</summary>
    procedure Offer(const AChanges: TArray<TAtlasSnapshotChange>; const ATarget: TAtlasSnapshotTarget;
      const ATime: string);
    /// <summary>Zeigt den Unterschied der Datei zu ihrem alten Stand; neue Dateien gegen einen leeren Text.</summary>
    procedure Compare(const AChange: TAtlasSnapshotChange; const ATarget: TAtlasSnapshotTarget);
    /// <summary>Liest den alten Stand aus der Antwort und zeigt den Unterschied zum jetzigen Text.</summary>
    procedure OldAnswered(const AChange: TAtlasSnapshotChange; const AAnswer: string);
    /// <summary>Dateien mit Fehlern des letzten gescheiterten Builds von AProject.</summary>
    function ErrorsOf(const AProject: string): TArray<string>;
  public
    /// <summary>Merkt die Dienste der IDE.</summary>
    constructor Create(const AServices: TAtlasSnapshotServices);
    /// <summary>Ein Compilerlauf ist zu Ende: bei Erfolg Stand merken, sonst die geänderten Dateien melden.
    /// </summary>
    procedure CompileFinished(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean);
    /// <summary>Befehl: geänderte Dateien des aktiven Projekts zeigen, eine zum Vergleich wählen.</summary>
    procedure Show;
    /// <summary>Pfade der Dateien mit Fehlern oder fatalen Fehlern.</summary>
    class function ErrorFiles(const AMessages: TArray<TAtlasCompilerMessage>): TArray<string>; static;
    /// <summary>Gleicher Pfad, ohne Groß-/Kleinschreibung und mit / wie \.</summary>
    class function SamePath(const APath1, APath2: string): Boolean; static;
    /// <summary>Änderungen aus der Antwort des Servers: Dateien mit Fehlern zuerst, sonst nach Pfad.</summary>
    class function ReadChanges(AAnswer: TJSONObject; const AErrorFiles: TArray<string>):
      TArray<TAtlasSnapshotChange>; static;
    /// <summary>Kurzliste für die Meldung: Namen ohne Ordner, Fehler markiert, höchstens ACount, Rest als Zahl.
    /// </summary>
    class function Summary(const AChanges: TArray<TAtlasSnapshotChange>; ACount: Integer): string; static;
    /// <summary>Art der Änderung als Text.</summary>
    class function KindText(AKind: TAtlasSnapshotKind): string; static;
  end;

implementation

uses
  Atlas.Text.Json,
  Atlas.IDE.Build.Snapshots.Hosting.Texts;

const
  cListSeparator = ', ';
  cShownInMessage = 6;

const
  cKindTexts: array[TAtlasSnapshotKind] of TAtlasSnapshotTextId = (
    TAtlasSnapshotTextId.KindChanged, TAtlasSnapshotTextId.KindAdded, TAtlasSnapshotTextId.KindRemoved);

function KindOf(const AName: string): TAtlasSnapshotKind;
begin
  if SameText(AName, 'added') then
  begin
    Result := TAtlasSnapshotKind.Added;
  end
  else if SameText(AName, 'removed') then
  begin
    Result := TAtlasSnapshotKind.Removed;
  end
  else
  begin
    Result := TAtlasSnapshotKind.Changed;
  end;
end;

function IsErrorFile(const AFile: string; const AErrors: TArray<string>): Boolean;
var
  mError: string;
begin
  Result := False;
  for mError in AErrors do
  begin
    if TAtlasSnapshotService.SamePath(AFile, mError) then
    begin
      Result := True;
      Break;
    end;
  end;
end;

{ TAtlasSnapshotService }

constructor TAtlasSnapshotService.Create(const AServices: TAtlasSnapshotServices);
begin
  inherited Create;
  FServices := AServices;
end;

class function TAtlasSnapshotService.SamePath(const APath1, APath2: string): Boolean;
begin
  Result := SameText(StringReplace(APath1, '/', '\', [rfReplaceAll]), StringReplace(APath2, '/', '\', [rfReplaceAll]));
end;

class function TAtlasSnapshotService.ErrorFiles(const AMessages: TArray<TAtlasCompilerMessage>): TArray<string>;
var
  mMessage: TAtlasCompilerMessage;
begin
  Result := nil;
  for mMessage in AMessages do
  begin
    if (mMessage.Severity in [TAtlasCompilerSeverity.Error, TAtlasCompilerSeverity.Fatal]) and
      (mMessage.FileName <> '') and not IsErrorFile(mMessage.FileName, Result) then
    begin
      Result := Result + [mMessage.FileName];
    end;
  end;
end;

class function TAtlasSnapshotService.ReadChanges(AAnswer: TJSONObject; const AErrorFiles: TArray<string>):
  TArray<TAtlasSnapshotChange>;
var
  mItem: TJSONObject;
  mChange: TAtlasSnapshotChange;
  mWithError, mOthers: TArray<TAtlasSnapshotChange>;
begin
  mWithError := nil;
  mOthers := nil;
  // Der Server liefert nach Pfad geordnet; die Reihenfolge bleibt in beiden Gruppen.
  for mItem in TJsonRead.Objects(AAnswer, 'changes') do
  begin
    mChange.Kind := KindOf(TJsonRead.Text(mItem, 'kind'));
    mChange.FileName := TJsonRead.Text(mItem, 'file');
    mChange.HasError := IsErrorFile(mChange.FileName, AErrorFiles);
    if mChange.HasError then
    begin
      mWithError := mWithError + [mChange];
    end
    else
    begin
      mOthers := mOthers + [mChange];
    end;
  end;
  Result := mWithError + mOthers;
end;

class function TAtlasSnapshotService.KindText(AKind: TAtlasSnapshotKind): string;
begin
  Result := TAtlasSnapshotTexts.Text(cKindTexts[AKind]);
end;

class function TAtlasSnapshotService.Summary(const AChanges: TArray<TAtlasSnapshotChange>; ACount: Integer): string;
var
  mNames: TArray<string>;
  mIndex: Integer;
  mName: string;
begin
  mNames := nil;
  for mIndex := 0 to Length(AChanges) - 1 do
  begin
    if mIndex >= ACount then
    begin
      mNames := mNames + [TAtlasSnapshotTexts.Fmt(TAtlasSnapshotTextId.More, [Length(AChanges) - ACount])];
      Break;
    end;
    mName := ExtractFileName(StringReplace(AChanges[mIndex].FileName, '/', '\', [rfReplaceAll]));
    if AChanges[mIndex].HasError then
    begin
      mName := mName + ' (' + TAtlasSnapshotTexts.Text(TAtlasSnapshotTextId.ErrorMark) + ')';
    end;
    mNames := mNames + [mName];
  end;
  Result := string.Join(cListSeparator, mNames);
end;

function TAtlasSnapshotService.Arguments(const ATarget: TAtlasSnapshotTarget; const AMode: string;
  const AFile: string): string;
begin
  Result := '[{"project":' + TJsonText.Quote(ATarget.Project) + ',"config":' + TJsonText.Quote(ATarget.Configuration) +
    ',"platform":' + TJsonText.Quote(ATarget.Platform) + ',"mode":' + TJsonText.Quote(AMode) + ',"keep":' +
    IntToStr(FServices.Keep()) + ',"file":' + TJsonText.Quote(AFile) + '}]';
end;

function TAtlasSnapshotService.ErrorsOf(const AProject: string): TArray<string>;
begin
  Result := nil;
  if SamePath(AProject, FErrorProject) then
  begin
    Result := FErrors;
  end;
end;

procedure TAtlasSnapshotService.NotifyStored(const ATarget: TAtlasSnapshotTarget; ATime: TDateTime;
  AKnown: Boolean; const AChanges: TArray<TAtlasSnapshotChange>);
begin
  if Assigned(FServices.Stored) then
  begin
    FServices.Stored(ATarget, ATime, AKnown, AChanges);
  end;
end;

procedure TAtlasSnapshotService.StoreAnswered(const ATarget: TAtlasSnapshotTarget; ATime: TDateTime;
  const AAnswer: string);
var
  mRoot: TJSONObject;
  mKnown: Boolean;
  mChanges: TArray<TAtlasSnapshotChange>;
begin
  mRoot := TJsonRead.ParseObject(AAnswer);
  if mRoot = nil then
  begin
    NotifyStored(ATarget, ATime, False, nil);
    Exit;
  end;
  try
    mKnown := TJsonRead.Flag(mRoot, 'known');
    mChanges := ReadChanges(mRoot, nil);
  finally
    mRoot.Free;
  end;
  NotifyStored(ATarget, ATime, mKnown, mChanges);
end;

procedure TAtlasSnapshotService.Store(const ATarget: TAtlasSnapshotTarget);
var
  mTime: TDateTime;
begin
  mTime := Now;
  // Ein Fehler beim Merken zeigt sich beim nächsten Vergleich; wer auf die Änderungen wartet, erfährt „unbekannt“.
  if not FServices.Run(Arguments(ATarget, 'store', ''),
    procedure(AAnswer: string)
    begin
      StoreAnswered(ATarget, mTime, AAnswer);
    end) then
  begin
    NotifyStored(ATarget, mTime, False, nil);
  end;
end;

procedure TAtlasSnapshotService.CompileFinished(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; ASucceeded: Boolean);
var
  mTarget: TAtlasSnapshotTarget;
begin
  if AProject.Background or (AProject.RequestedBy <> '') or not (AProject.Kind in [TAtlasCompileKind.Make,
    TAtlasCompileKind.Build]) or (FServices.Keep() <= 0) then
  begin
    Exit;
  end;
  mTarget.Project := AProject.FileName;
  mTarget.Configuration := AProject.Configuration;
  mTarget.Platform := AProject.Platform;
  if ASucceeded then
  begin
    FErrors := nil;
    FErrorProject := '';
    Store(mTarget);
  end
  else
  begin
    FErrors := ErrorFiles(AMessages);
    FErrorProject := AProject.FileName;
    Query(mTarget, False);
  end;
end;

procedure TAtlasSnapshotService.Query(const ATarget: TAtlasSnapshotTarget; AInteractive: Boolean);
begin
  if not FServices.Run(Arguments(ATarget, 'changes', ''),
    procedure(AAnswer: string)
    begin
      QueryAnswered(ATarget, AInteractive, AAnswer);
    end) and AInteractive then
  begin
    FServices.Message(TAtlasSnapshotTexts.Text(TAtlasSnapshotTextId.ServerUnavailable));
  end;
end;

procedure TAtlasSnapshotService.QueryAnswered(const ATarget: TAtlasSnapshotTarget; AInteractive: Boolean;
  const AAnswer: string);
var
  mRoot: TJSONObject;
  mChanges: TArray<TAtlasSnapshotChange>;
  mKnown, mPending: Boolean;
  mTime: string;
begin
  mRoot := TJsonRead.ParseObject(AAnswer);
  if mRoot = nil then
  begin
    if AInteractive then
    begin
      FServices.Message(TAtlasSnapshotTexts.Text(TAtlasSnapshotTextId.AnswerInvalid));
    end;
    Exit;
  end;
  try
    mKnown := TJsonRead.Flag(mRoot, 'known');
    mPending := TJsonRead.Flag(mRoot, 'pending');
    mTime := TJsonRead.Text(mRoot, 'time');
    mChanges := ReadChanges(mRoot, ErrorsOf(ATarget.Project));
  finally
    mRoot.Free;
  end;
  if mPending and AInteractive then
  begin
    FServices.Message(TAtlasSnapshotTexts.Text(TAtlasSnapshotTextId.Pending));
  end
  else if not mKnown and AInteractive then
  begin
    FServices.Message(TAtlasSnapshotTexts.Text(TAtlasSnapshotTextId.NothingStored));
  end
  else if mKnown and not mPending then
  begin
    Report(mChanges, AInteractive, ATarget, mTime);
  end;
end;

procedure TAtlasSnapshotService.Report(const AChanges: TArray<TAtlasSnapshotChange>; AInteractive: Boolean;
  const ATarget: TAtlasSnapshotTarget; const ATime: string);
begin
  if Length(AChanges) = 0 then
  begin
    FServices.Message(TAtlasSnapshotTexts.Text(TAtlasSnapshotTextId.NoChange));
  end
  else if AInteractive then
  begin
    Offer(AChanges, ATarget, ATime);
  end
  else
  begin
    FServices.Message(TAtlasSnapshotTexts.Fmt(TAtlasSnapshotTextId.Summary,
      [Length(AChanges), Summary(AChanges, cShownInMessage)]));
  end;
end;

procedure TAtlasSnapshotService.Offer(const AChanges: TArray<TAtlasSnapshotChange>;
  const ATarget: TAtlasSnapshotTarget; const ATime: string);
begin
  // Die Frage ist modal: nicht im Rückruf des Servers, sondern danach im Hauptthread.
  FServices.Defer(
    procedure
    var
      mFile: string;
      mChange: TAtlasSnapshotChange;
    begin
      mFile := FServices.Choose(AChanges, ATime);
      for mChange in AChanges do
      begin
        if (mFile <> '') and SamePath(mChange.FileName, mFile) then
        begin
          Compare(mChange, ATarget);
          Break;
        end;
      end;
    end);
end;

procedure TAtlasSnapshotService.Compare(const AChange: TAtlasSnapshotChange; const ATarget: TAtlasSnapshotTarget);
var
  mCurrent: string;
begin
  mCurrent := '';
  if AChange.Kind = TAtlasSnapshotKind.Added then
  begin
    mCurrent := FServices.CurrentText(AChange.FileName);
    FServices.ShowDiff(AChange.FileName, '', mCurrent);
    Exit;
  end;
  if not FServices.Run(Arguments(ATarget, 'file', AChange.FileName),
    procedure(AAnswer: string)
    begin
      OldAnswered(AChange, AAnswer);
    end) then
  begin
    FServices.Message(TAtlasSnapshotTexts.Text(TAtlasSnapshotTextId.ServerUnavailable));
  end;
end;

procedure TAtlasSnapshotService.OldAnswered(const AChange: TAtlasSnapshotChange; const AAnswer: string);
var
  mRoot: TJSONObject;
  mFound: Boolean;
  mOld: string;
begin
  mRoot := TJsonRead.ParseObject(AAnswer);
  if mRoot = nil then
  begin
    FServices.Message(TAtlasSnapshotTexts.Text(TAtlasSnapshotTextId.AnswerInvalid));
    Exit;
  end;
  try
    mFound := TJsonRead.Flag(mRoot, 'found');
    mOld := TJsonRead.Text(mRoot, 'text');
  finally
    mRoot.Free;
  end;
  if mFound then
  begin
    FServices.ShowDiff(AChange.FileName, mOld, FServices.CurrentText(AChange.FileName));
  end
  else
  begin
    FServices.Message(TAtlasSnapshotTexts.Text(TAtlasSnapshotTextId.NoOldContent));
  end;
end;

procedure TAtlasSnapshotService.Show;
var
  mTarget: TAtlasSnapshotTarget;
begin
  mTarget := FServices.Active();
  if mTarget.Project = '' then
  begin
    FServices.Message(TAtlasSnapshotTexts.Text(TAtlasSnapshotTextId.NoProject));
    Exit;
  end;
  Query(mTarget, True);
end;

end.
