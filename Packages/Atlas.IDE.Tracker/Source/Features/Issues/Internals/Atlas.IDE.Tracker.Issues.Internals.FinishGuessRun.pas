/// <summary>Ablauf der KI-Einschätzung beim Beenden: Änderungen im Hintergrund lesen, den Anbieter fragen, die Antwort
/// festhalten.</summary>
/// <remarks>
/// KI-Einschätzung beim Beenden eines Issues (#2053, Teil 2), ohne VCL, Open Tools API und Netz; alles von außen kommt
/// über TAtlasFinishGuessHooks. Die Prüfung (Atlas.IDE.Tracker.Issues.Internals.FinishRun) reicht Beschreibung und
/// geänderte Zeilen herein; sind beide da, geht es los:
/// - Dateien, die assistants.exclude ausnimmt, fallen weg, bevor etwas gelesen wird; ihre Zahl steht im Ergebnis. Bei
///   subst- und Netzlaufwerken nennt Git die Dateien anders als die IDE: Dann gilt die Ausnahme für jeden Pfad, unter
///   dem die IDE die Datei kennen kann; im Zweifel bleibt sie hier.
/// - Lesen und Auszug laufen im Hintergrund, die Anfrage stellt der Hauptthread.
/// - Ohne Punkte in der Checkliste gibt es nichts zu fragen und keinen Abschnitt.
/// - Der Anbieter gehört einem anderen Modul, das jederzeit gehen darf. Gehalten wird er nur, solange eine Anfrage
///   offen ist; der Dialog kann danach beliebig lange offen bleiben.
/// Das Zeitlimit zählt ab dem Beginn und unabhängig von den festen Prüfungen: Ein langsamer Server nimmt dem Anbieter
/// keine Zeit weg, und niemand wartet auf die Einschätzung. Nach Zeitlimit oder Stop sind Lesen und Anfrage
/// abgebrochen, und späte Antworten zählen nicht. Hauptthread, bis auf Load.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.FinishGuessRun;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.Plugin.Problems.NewCode,
  Atlas.IDE.Tracker.Issues.Internals.FinishCheck,
  Atlas.IDE.Tracker.Issues.Internals.FinishExcerpt;

type
  /// <summary>Führt AWork im Hintergrund aus und danach ADone im Hauptthread. False = nicht gestartet, ADone kommt
  /// nie.</summary>
  TAtlasFinishBackground = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Quellen der Einschätzung; ohne Ai gibt es keine.</summary>
  TAtlasFinishGuessSources = record
    /// <summary>Der bereite KI-Anbieter von jetzt, nil, wenn es keinen mehr gibt. Ohne Methode: abgeschaltet oder
    /// keiner eingerichtet.</summary>
    Ai: TFunc<IAtlasAiText>;
    /// <summary>Arbeit im Hintergrund.</summary>
    Background: TAtlasFinishBackground;
    /// <summary>Text der Datei, '' wenn sie fehlt oder nicht lesbar ist; im Hintergrund gerufen.</summary>
    Load: TFunc<string, string>;
    /// <summary>Projektdatei, wie die IDE sie nennt; '' = unbekannt.</summary>
    Project: string;
  end;

  /// <summary>Quellen, Zeitlimit und Meldung.</summary>
  TAtlasFinishGuessHooks = record
    /// <summary>Anbieter, Hintergrund und Dateien.</summary>
    Sources: TAtlasFinishGuessSources;
    /// <summary>Startet das Zeitlimit und ruft an dessen Ende.</summary>
    StartLimit: TFunc<TProc, IInterface>;
    /// <summary>Der Stand hat sich geändert (State neu lesen).</summary>
    Changed: TProc;
  end;

  /// <summary>Eine Einschätzung.</summary>
  IAtlasFinishGuessRun = interface
    ['{7D3C5E0A-41B6-4F0E-9A8D-2C6B1F5E7A94}']
    /// <summary>Die Beschreibung ADescription mit der Checkliste liegt vor.</summary>
    procedure Described(const ADescription: string);
    /// <summary>Die geänderten Zeilen AAnswer liegen vor.</summary>
    procedure Compared(const AAnswer: TAtlasChangedAnswer);
    /// <summary>Beschreibung oder geänderte Zeilen kommen nicht mehr: Was noch nicht begonnen hat, entfällt.</summary>
    procedure GiveUp;
    /// <summary>Anfrage abbrechen; danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Jetziger Stand.</summary>
    function State: TAtlasFinishGuesses;
  end;

  /// <summary>Arbeit im Hintergrund: Dateien lesen und den Auszug bauen. Kennt den Ablauf nicht, damit der
  /// Hintergrund ihn nicht festhält.</summary>
  IAtlasFinishExcerptWork = interface
    ['{B5A1D0F2-6C3E-4B77-8F19-0E4D2A9C5B63}']
    /// <summary>Lesen und bauen; einmal, im Hintergrund.</summary>
    procedure Execute;
    /// <summary>Nach der laufenden Datei aufhören. Aus dem Hauptthread.</summary>
    procedure Cancel;
    /// <summary>Der fertige Auszug; leer, wenn Execute scheiterte oder abgebrochen ist.</summary>
    function Excerpt: TAtlasFinishExcerpt;
  end;

  /// <summary>Fragt den KI-Anbieter, welche Punkte die Änderung belegt.</summary>
  TAtlasFinishGuessRun = class(TInterfacedObject, IAtlasFinishGuessRun)
  private
    FHooks: TAtlasFinishGuessHooks;
    FState: TAtlasFinishGuesses;
    /// <summary>Punkte der Checkliste; nil, solange die Beschreibung fehlt.</summary>
    FItems: TArray<string>;
    /// <summary>Geänderte Zeilen und ob sie vorliegen.</summary>
    FAnswer: TAtlasChangedAnswer;
    FCompared: Boolean;
    /// <summary>Takt des Zeitlimits.</summary>
    FLimit: IInterface;
    /// <summary>Laufendes Lesen; nil ohne.</summary>
    FWork: IAtlasFinishExcerptWork;
    /// <summary>Was gefragt wurde.</summary>
    FExcerpt: TAtlasFinishExcerpt;
    /// <summary>Anbieter und Nummer der offenen Anfrage; nil und 0 ohne.</summary>
    FAi: IAtlasAiText;
    FTicket: Integer;
    /// <summary>Hat das Lesen begonnen? Ist nichts mehr zu erwarten?</summary>
    FBegun, FEnded: Boolean;
    /// <summary>Beginnen, sobald Punkte und geänderte Zeilen da sind.</summary>
    procedure BeginIfReady;
    /// <summary>Darf AFileName an AAi, unter dem Pfad von Git und unter dem der IDE?</summary>
    function MayGo(const AAi: IAtlasAiText; const AFileName: string): Boolean;
    /// <summary>Geänderte Quelltexte, die an AAi dürfen; zählt die übrigen. nil ohne AAi.</summary>
    function Shareable(const AAi: IAtlasAiText): TArray<TAtlasChangedFile>;
    /// <summary>AFiles im Hintergrund lesen und kürzen. False = nicht gestartet.</summary>
    function Read(const AFiles: TArray<TAtlasChangedFile>): Boolean;
    /// <summary>Der Auszug AExcerpt ist fertig: den Anbieter fragen.</summary>
    procedure Ask(const AExcerpt: TAtlasFinishExcerpt);
    /// <summary>Ergebnis AResult des Anbieters übernehmen.</summary>
    procedure Answered(const AResult: TAtlasAiTextResult);
    /// <summary>Es gibt keine Einschätzung; AReason nennt, warum.</summary>
    procedure Miss(const AReason: string);
    /// <summary>Lesen und offene Anfrage abbrechen, den Anbieter loslassen.</summary>
    procedure Release;
  public
    /// <summary>Einschätzung über AHooks; ohne AHooks.Sources.Ai gibt es keine, und jeder Aufruf ist wirkungslos.
    /// </summary>
    constructor Create(const AHooks: TAtlasFinishGuessHooks);
    /// <inheritdoc/>
    procedure Described(const ADescription: string);
    /// <inheritdoc/>
    procedure Compared(const AAnswer: TAtlasChangedAnswer);
    /// <inheritdoc/>
    procedure GiveUp;
    /// <inheritdoc/>
    procedure Stop;
    /// <inheritdoc/>
    function State: TAtlasFinishGuesses;
  end;

implementation

uses
  System.Math,
  System.Generics.Collections,
  Atlas.Plugin.Editor.SourceFiles,
  Atlas.IDE.Tracker.Issues.Internals.FinishGuess;

const
  /// <summary>Endung eines Packages.</summary>
  cPackageExt = '.dpk';

type
  /// <summary>Liest Dateien und baut den Auszug.</summary>
  TExcerptWork = class(TInterfacedObject, IAtlasFinishExcerptWork)
  private
    FItems: TArray<string>;
    FRoot: string;
    FFiles: TArray<TAtlasChangedFile>;
    FLoad: TFunc<string, string>;
    FExcerpt: TAtlasFinishExcerpt;
    /// <summary>Vom Hauptthread gesetzt, vom Hintergrund je Datei gelesen.</summary>
    FCancelled: Boolean;
  public
    /// <summary>Auszug aus AFiles in ARoot zu den Punkten AItems; ALoad liest eine Datei.</summary>
    constructor Create(const AItems: TArray<string>; const ARoot: string; const AFiles: TArray<TAtlasChangedFile>;
      const ALoad: TFunc<string, string>);
    /// <inheritdoc/>
    procedure Execute;
    /// <inheritdoc/>
    procedure Cancel;
    /// <inheritdoc/>
    function Excerpt: TAtlasFinishExcerpt;
  end;

{ TExcerptWork }

constructor TExcerptWork.Create(const AItems: TArray<string>; const ARoot: string;
  const AFiles: TArray<TAtlasChangedFile>; const ALoad: TFunc<string, string>);
begin
  inherited Create;
  FItems := AItems;
  FRoot := ARoot;
  FFiles := AFiles;
  FLoad := ALoad;
end;

procedure TExcerptWork.Execute;
var
  mFile: TAtlasChangedFile;
  mExcerpts: TAtlasFinishExcerpts;
begin
  mExcerpts := TAtlasFinishExcerpts.Create(FRoot);
  try
    for mFile in FFiles do
    begin
      if FCancelled then
      begin
        Exit;
      end;
      mExcerpts.Add(mFile, FLoad(mFile.FileName));
    end;
    FExcerpt := mExcerpts.Build(TAtlasFinishGuessing.RoomFor(FItems));
  finally
    mExcerpts.Free;
  end;
end;

procedure TExcerptWork.Cancel;
begin
  FCancelled := True;
end;

function TExcerptWork.Excerpt: TAtlasFinishExcerpt;
begin
  Result := FExcerpt;
end;

/// <summary>AWork als Arbeit für den Hintergrund. Eigene Routine: So fängt die Arbeit nicht den Ablauf ein; ihn hält
/// nur die Meldung danach fest.</summary>
function Executing(const AWork: IAtlasFinishExcerptWork): TProc;
var
  mWork: IAtlasFinishExcerptWork;
begin
  mWork := AWork;
  Result :=
    procedure
    begin
      mWork.Execute;
    end;
end;

/// <summary>Darf AFileName an AAi unter jedem Namen, den die IDE dafür haben kann? AProject ist ihre Projektdatei; ihr
/// Laufwerk zeigt auf irgendeinen Ordner über der Datei. Darum gilt jedes Ende des Pfads unter jedem Ordner über dem
/// Projekt.</summary>
function MayGoAsInIde(const AAi: IAtlasAiText; const AProject, AFileName: string): Boolean;
var
  mFolder, mFile: string;
  mIndex: Integer;
begin
  Result := True;
  mFile := AFileName.Replace('/', PathDelim);
  mFolder := AProject.Replace('/', PathDelim);
  repeat
    mFolder := Copy(mFolder, 1, LastDelimiter(PathDelim, mFolder) - 1);
    for mIndex := 1 to Length(mFile) do
    begin
      if (mFolder <> '') and (mFile[mIndex] = PathDelim) then
      begin
        Result := Result and AAi.Shareable(mFolder + Copy(mFile, mIndex, MaxInt));
      end;
    end;
  until not Result or (mFolder = '');
end;

/// <summary>Zeigt AFileName Punkte? Ein Package zählt nur Units auf, daran zeigt sich keiner.</summary>
function ShowsItems(const AFileName: string): Boolean;
begin
  Result := TAtlasSourceFiles.IsPascal(AFileName) and not SameText(ExtractFileExt(AFileName), cPackageExt);
end;

{ TAtlasFinishGuessRun }

constructor TAtlasFinishGuessRun.Create(const AHooks: TAtlasFinishGuessHooks);
begin
  inherited Create;
  FHooks := AHooks;
  FState.Progress := TAtlasFinishProgress.Running;
end;

function TAtlasFinishGuessRun.State: TAtlasFinishGuesses;
begin
  Result := FState;
end;

procedure TAtlasFinishGuessRun.Described(const ADescription: string);
begin
  if not Assigned(FHooks.Sources.Ai) then
  begin
    Exit;
  end;
  FItems := TAtlasFinishCheck.ItemTexts(ADescription, False);
  FState.Left := Max(0, Length(FItems) - TAtlasFinishGuessing.cMaxItems);
  FItems := Copy(FItems, 0, TAtlasFinishGuessing.cMaxItems);
  // Auch nach GiveUp: Der Abschnitt sagt dann „nicht geprüft“, in welcher Reihenfolge es auch kam.
  FState.Wanted := FItems <> nil;
  BeginIfReady;
end;

procedure TAtlasFinishGuessRun.Compared(const AAnswer: TAtlasChangedAnswer);
begin
  FAnswer := AAnswer;
  FCompared := True;
  BeginIfReady;
end;

procedure TAtlasFinishGuessRun.GiveUp;
begin
  if Assigned(FHooks.Sources.Ai) and not FBegun then
  begin
    Miss('');
  end;
end;

procedure TAtlasFinishGuessRun.BeginIfReady;
var
  mFiles: TArray<TAtlasChangedFile>;
  mKeep: IAtlasFinishGuessRun;
  mOwner: TAtlasFinishGuessRun;
begin
  if FBegun or FEnded or not FCompared or (FItems = nil) then
  begin
    Exit;
  end;
  FBegun := True;
  mKeep := Self;
  mOwner := Self;
  FLimit := FHooks.StartLimit(
    procedure
    begin
      if mKeep <> nil then
      begin
        // Der Takt läuft bis Stop weiter: In seinem eigenen Aufruf gibt man ihn nicht frei.
        mOwner.Miss('');
      end;
    end);
  mFiles := Shareable(FHooks.Sources.Ai());
  if (mFiles = nil) or not Read(mFiles) then
  begin
    Miss('');
  end;
end;

function TAtlasFinishGuessRun.MayGo(const AAi: IAtlasAiText; const AFileName: string): Boolean;
var
  mName: string;
begin
  Result := AAi.Shareable(AFileName);
  if Result and not TAtlasFinishExcerpts.TryRelative(FAnswer.Root, FHooks.Sources.Project, mName) then
  begin
    Result := MayGoAsInIde(AAi, FHooks.Sources.Project, AFileName);
  end;
end;

function TAtlasFinishGuessRun.Shareable(const AAi: IAtlasAiText): TArray<TAtlasChangedFile>;
var
  mFile: TAtlasChangedFile;
  mFiles: TList<TAtlasChangedFile>;
begin
  Result := nil;
  if AAi = nil then
  begin
    Exit;
  end;
  FState.Provider := AAi.ProviderName;
  mFiles := TList<TAtlasChangedFile>.Create;
  try
    for mFile in FAnswer.Files do
    begin
      if ShowsItems(mFile.FileName) then
      begin
        if MayGo(AAi, mFile.FileName) then
        begin
          mFiles.Add(mFile);
        end
        else
        begin
          Inc(FState.Withheld);
        end;
      end;
    end;
    Result := mFiles.ToArray;
  finally
    mFiles.Free;
  end;
end;

function TAtlasFinishGuessRun.Read(const AFiles: TArray<TAtlasChangedFile>): Boolean;
var
  mKeep: IAtlasFinishGuessRun;
  mOwner: TAtlasFinishGuessRun;
  mWork: IAtlasFinishExcerptWork;
begin
  mKeep := Self;
  mOwner := Self;
  mWork := TExcerptWork.Create(FItems, FAnswer.Root, AFiles, FHooks.Sources.Load);
  FWork := mWork;
  Result := FHooks.Sources.Background(Executing(mWork),
    procedure
    begin
      if (mKeep <> nil) and not mOwner.FEnded then
      begin
        mOwner.Ask(mWork.Excerpt);
      end;
    end);
end;

procedure TAtlasFinishGuessRun.Ask(const AExcerpt: TAtlasFinishExcerpt);
var
  mKeep: IAtlasFinishGuessRun;
  mOwner: TAtlasFinishGuessRun;
  mAi: IAtlasAiText;
  mTicket: Integer;
begin
  FWork := nil;
  // Seit dem Beginn kann das Modul KI-Assistenten gegangen sein.
  mAi := FHooks.Sources.Ai();
  if (AExcerpt.Files = nil) or (mAi = nil) then
  begin
    Miss('');
    Exit;
  end;
  FExcerpt := AExcerpt;
  FAi := mAi;
  mKeep := Self;
  mOwner := Self;
  mTicket := mAi.Ask(TAtlasFinishGuessing.Request(FItems, AExcerpt),
    procedure(const AResult: TAtlasAiTextResult)
    begin
      if (mKeep <> nil) and not mOwner.FEnded then
      begin
        mOwner.Answered(AResult);
      end;
    end);
  if not FEnded then
  begin
    FTicket := mTicket;
  end
  else if mTicket > 0 then
  begin
    // Während Ask angehalten: Release kannte die Nummer noch nicht.
    mAi.Cancel(mTicket);
  end;
end;

procedure TAtlasFinishGuessRun.Answered(const AResult: TAtlasAiTextResult);
begin
  // Beantwortet: nichts mehr abzubrechen.
  FTicket := 0;
  case AResult.Status of
    TAtlasAiTextStatus.Ok:
      begin
        if TAtlasFinishGuessing.TryParse(AResult.Text, FItems, FExcerpt, FState.Items) then
        begin
          FEnded := True;
          FState.Progress := TAtlasFinishProgress.Done;
          Release;
          FHooks.Changed();
        end
        else
        begin
          Miss(TAtlasFinishCheck.Text(TAtlasFinishText.GuessUnreadable));
        end;
      end;
    TAtlasAiTextStatus.Failed:
      Miss(AResult.Error);
    TAtlasAiTextStatus.Cancelled, TAtlasAiTextStatus.NotReady:
      // Das Modul KI-Assistenten geht oder der Anbieter ist nicht mehr eingerichtet.
      Miss('');
  end;
end;

procedure TAtlasFinishGuessRun.Miss(const AReason: string);
begin
  if FEnded then
  begin
    Exit;
  end;
  FEnded := True;
  FState.Progress := TAtlasFinishProgress.Missed;
  FState.Reason := AReason;
  Release;
  FHooks.Changed();
end;

procedure TAtlasFinishGuessRun.Release;
begin
  if FWork <> nil then
  begin
    FWork.Cancel;
  end;
  if (FAi <> nil) and (FTicket > 0) then
  begin
    FAi.Cancel(FTicket);
  end;
  FWork := nil;
  FAi := nil;
  FTicket := 0;
end;

procedure TAtlasFinishGuessRun.Stop;
begin
  FEnded := True;
  Release;
  FLimit := nil;
  FHooks := Default(TAtlasFinishGuessHooks);
end;

end.
