unit Atlas.IDE.Bookmarks.Marks.Internals.NoteActions.Tests;

// Notizen neu anheften und umziehen (#3334): Einträge im Kontextmenü der Liste, Suche nach der verschobenen Methode
// über den Server, Befehle der Palette. Notizbuch, Editor und Server sind Ersatz im Speicher.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteStore,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteActions,
  Atlas.Tests.MarksIde;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasNoteActionsTests = class
  private
    /// <summary>Geprüfter Dienst.</summary>
    FActions: TAtlasIdeNoteActions;
    /// <summary>Hält FActions am Leben.</summary>
    FKeep: IInterface;
    FLanguage: TAtlasLanguage;
    FBook: TAtlasNoteBook;
    FTexts: TDictionary<string, string>;
    FFake: TTestMarksIde;
    FIde: IAtlasMarksIde;
    /// <summary>Methoden, nach denen der Server gefragt wurde.</summary>
    FAsked: string;
    /// <summary>Offene Antwort des Servers.</summary>
    FAnswer: TProc<TArray<string>>;
    FMessage: string;
    /// <summary>Uhr der Suche in Millisekunden.</summary>
    FNow: UInt64;
    FChanges: Integer;
    /// <summary>Dienste der Tests; AWithServer: mit Symbolsuche.</summary>
    function Base(AWithServer: Boolean): TAtlasMarksBase;
    function Hooks: TAtlasNoteActionHooks;
    /// <summary>Notiz an der Zeile „Result“ von TKunde.Runde.</summary>
    function AddNote: string;
    /// <summary>Beschriftungen der Einträge zur Notiz AId, mit „|“ getrennt.</summary>
    function Captions(const AId: string): string;
    /// <summary>Führt den Eintrag AIndex des Kontextmenüs zur Notiz AId aus.</summary>
    procedure Run(const AId: string; AIndex: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FoundNoteHasNoExtraEntries;
    /// <summary>„Zeile geändert“ lässt sich in der Liste bestätigen.</summary>
    [Test]
    procedure ChangedLineIsConfirmed;
    [Test]
    procedure OrphanIsPinnedToCursorLine;
    /// <summary>Eine Datei eines anderen Projekts der Gruppe nimmt die Notiz nicht auf.</summary>
    [Test]
    procedure PinRefusesOtherProject;
    /// <summary>Die Methode steht jetzt in einer anderen Unit: Der Umzug steht vor „An Cursorzeile heften“.</summary>
    [Test]
    procedure MovedMethodIsOfferedAndTaken;
    /// <summary>Überladung mit anderen Parametern, eigene Datei und fremdes Projekt sind kein Ziel.</summary>
    [Test]
    procedure OtherSignatureAndProjectAreNoTarget;
    /// <summary>Mehrere passende Units: je eine zur Auswahl, gleichnamige mit Ordner.</summary>
    [Test]
    procedure SeveralTargetsAreListed;
    [Test]
    procedure WithoutServerOnlyMoveIsMissing;
    /// <summary>Ohne laufenden Server hat niemand gesucht: Der Befehl sagt das, statt die Methode für gelöscht zu
    /// erklären.</summary>
    [Test]
    procedure MoveWithoutServerSaysSo;
    /// <summary>Jede Methode nur einmal fragen, eine nach der anderen.</summary>
    [Test]
    procedure AsksEachMethodOnce;
    [Test]
    procedure PaletteCommandsReportNothingToDo;
    [Test]
    procedure PaletteCommandsChooseNote;
    /// <summary>Öffnet jemand während der Suche des Befehls die Liste, kommt die Auswahl trotzdem (#4308).</summary>
    [Test]
    procedure ListSearchDoesNotStopTheCommand;
    /// <summary>Wer inzwischen weiterschreibt, bekommt statt der Auswahl eine Meldung mit einem Knopf dafür (#4308).
    /// </summary>
    [Test]
    procedure TypingOnTurnsTheChoiceIntoAMessage;
    /// <summary>Der Befehl meldet den Beginn und fragt nach der Zeitgrenze nicht weiter (#4308).</summary>
    [Test]
    procedure CommandSearchIsLimited;
    /// <summary>Nach dem Abmelden erreicht keine Antwort mehr das Modul (Regel 3).</summary>
    [Test]
    procedure AnswerAfterReleaseIsIgnored;
  end;

implementation

uses
  Atlas.Text.Anchors.Line,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Sources,
  Atlas.IDE.Base.Foundation.Results;

const
  cProject = 'C:\Projekte\Demo.dproj';
  cFile = 'C:\Projekte\Kunde.pas';
  cNewFile = 'C:\Projekte\Neu\Runden.pas';
  cOtherFile = 'C:\Fremd\Runden.pas';
  cMethodLine = '  Result := Round(X * 100) / 100;';

/// <summary>Unit AName mit TKunde.Runde(AType); ohne ABody nur die leere Klasse.</summary>
function UnitText(const AName, AType: string; ABody: Boolean): string;
begin
  Result := 'unit ' + AName + ';'#10'interface'#10'type'#10'  TKunde = class'#10;
  if ABody then
  begin
    Result := Result + '    function Runde(X: ' + AType + '): Double;'#10;
  end;
  Result := Result + '  end;'#10'implementation'#10;
  if ABody then
  begin
    Result := Result + 'function TKunde.Runde(X: ' + AType + '): Double;'#10'begin'#10 + cMethodLine + #10'end;'#10;
  end;
  Result := Result + 'end.'#10;
end;

/// <summary>Zeile (0-basiert) mit ALine in AText; -1 ohne.</summary>
function LineOf(const AText, ALine: string): Integer;
var
  mLines: TArray<string>;
begin
  mLines := TAtlasLineAnchors.Lines(AText);
  for Result := 0 to High(mLines) do
  begin
    if mLines[Result] = ALine then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

{ TAtlasNoteActionsTests }

procedure TAtlasNoteActionsTests.Setup;
begin
  FNow := 1000;
  FActions := TAtlasIdeNoteActions.Create(
    function: UInt64
    begin
      Result := FNow;
    end);
  FKeep := FActions;
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FTexts := TDictionary<string, string>.Create;
  FTexts.Add(cFile, UnitText('Kunde', 'Double', True));
  FBook := TAtlasNoteBook.Create(cProject);
  FAsked := '';
  FMessage := '';
  FChanges := 0;
  FAnswer := nil;
  FFake := TTestMarksIde.Create;
  FIde := FFake;
  FActions.Start(Base(True), FIde, Hooks);
end;

procedure TAtlasNoteActionsTests.TearDown;
begin
  if FActions <> nil then
  begin
    FActions.Release;
  end;
  FActions := nil;
  FKeep := nil;
  FAnswer := nil;
  FFake := nil;
  FIde := nil;
  FBook := Default(TAtlasNoteBook);
  FAsked := '';
  FMessage := '';
  FreeAndNil(FTexts);
  TAtlasNotificationCenter.ReleaseDefault;
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasNoteActionsTests.Base(AWithServer: Boolean): TAtlasMarksBase;
begin
  Result := Default(TAtlasMarksBase);
  Result.Message :=
    procedure(AText: string)
    begin
      FMessage := AText;
    end;
  Result.CurrentText :=
    function(AFileName: string): string
    var
      mText: string;
    begin
      Result := '';
      if FTexts.TryGetValue(AFileName, mText) then
      begin
        Result := mText;
      end;
    end;
  Result.ProjectOf :=
    function(const AFileName: string): string
    begin
      Result := cProject;
      if AFileName = cOtherFile then
      begin
        Result := 'C:\Fremd\Fremd.dproj';
      end;
    end;
  if AWithServer then
  begin
    Result.FindMethod :=
      function(const AMethod: string; const ADone: TProc<TArray<string>>): Boolean
      begin
        FAsked := FAsked + AMethod + ';';
        FAnswer := ADone;
        Result := True;
      end;
  end;
end;

function TAtlasNoteActionsTests.Hooks: TAtlasNoteActionHooks;
begin
  Result.Book :=
    function(AProject: string): TAtlasNoteBook
    begin
      Result := FBook;
    end;
  Result.Change :=
    function(const AProject: string; const AChange: TAtlasNoteBookChange; const ASelectId: string): Boolean
    begin
      Result := AChange(FBook);
      if Result then
      begin
        Inc(FChanges);
      end;
    end;
  Result.ListProject :=
    function: string
    begin
      Result := cProject;
    end;
end;

function TAtlasNoteActionsTests.AddNote: string;
begin
  Result := FBook.Add(cFile, TAtlasLineAnchors.Lines(FTexts[cFile]), LineOf(FTexts[cFile], cMethodLine), 'Rundung', 0);
end;

function TAtlasNoteActionsTests.Captions(const AId: string): string;
var
  mCommand: TAtlasResultsItemCommand;
begin
  Result := '';
  for mCommand in FActions.Menu(AId) do
  begin
    Result := Result + mCommand.Caption + '|';
  end;
end;

procedure TAtlasNoteActionsTests.Run(const AId: string; AIndex: Integer);
var
  mCommands: TArray<TAtlasResultsItemCommand>;
begin
  mCommands := FActions.Menu(AId);
  mCommands[AIndex].Run(AId);
end;

procedure TAtlasNoteActionsTests.FoundNoteHasNoExtraEntries;
begin
  Assert.AreEqual('', Captions(AddNote));
  Assert.AreEqual('', Captions('fehlt'));
end;

procedure TAtlasNoteActionsTests.ChangedLineIsConfirmed;
var
  mId: string;
begin
  mId := AddNote;
  // Auch die Nachbarzeilen sind neu: Sonst fände der Zeilenanker die Notiz wieder.
  FTexts[cFile] := FTexts[cFile].Replace(cMethodLine, '  if X > 0 then'#10'    Exit(X);'#10'  Result := 0;');
  FBook.Relocate(cFile, TAtlasLineAnchors.Lines(FTexts[cFile]));
  Assert.IsTrue(FBook.Notes[0].LineChanged, 'Vorbedingung');
  Assert.AreEqual('Zeile bestätigen|', Captions(mId));
  Run(mId, 0);
  Assert.IsFalse(FBook.Notes[0].LineChanged);
  Assert.AreEqual('if X > 0 then', FBook.Notes[0].Anchor.Text);
  Assert.AreEqual(1, FChanges, 'gespeichert');
  Assert.AreEqual('', Captions(mId));
end;

procedure TAtlasNoteActionsTests.OrphanIsPinnedToCursorLine;
var
  mId: string;
begin
  mId := AddNote;
  FBook.OrphanFile(cFile);
  FTexts.Add(cNewFile, UnitText('Runden', 'Double', True));
  FFake.Active(cNewFile, 3);
  Assert.AreEqual('An Cursorzeile heften|', Captions(mId));
  Run(mId, 0);
  Assert.AreEqual(cNewFile, FBook.Notes[0].FileName);
  Assert.AreEqual(3, FBook.Notes[0].Line);
  Assert.IsFalse(FBook.Notes[0].Orphaned);
  Assert.AreEqual(1, FChanges, 'sofort gespeichert');
end;

procedure TAtlasNoteActionsTests.PinRefusesOtherProject;
var
  mId: string;
begin
  mId := AddNote;
  FBook.OrphanFile(cFile);
  FTexts.Add(cOtherFile, UnitText('Runden', 'Double', True));
  FFake.Active(cOtherFile, 3);
  Run(mId, 0);
  Assert.IsTrue(FBook.Notes[0].Orphaned);
  Assert.AreEqual('Die Datei im Editor gehört nicht zu Demo.dproj.', FMessage);
  FFake.Active('', -1);
  Run(mId, 0);
  Assert.AreEqual('Für eine Notiz zuerst eine Datei im Editor öffnen.', FMessage);
  Assert.AreEqual(0, FChanges);
end;

procedure TAtlasNoteActionsTests.MovedMethodIsOfferedAndTaken;
var
  mId: string;
begin
  mId := AddNote;
  FTexts.Add(cNewFile, UnitText('Runden', 'Double', True));
  FTexts[cFile] := UnitText('Kunde', 'Double', False);
  FBook.Relocate(cFile, TAtlasLineAnchors.Lines(FTexts[cFile]));
  Assert.IsTrue(FBook.Notes[0].Orphaned, 'Vorbedingung');
  FActions.FindMoves(cProject, nil);
  Assert.AreEqual('TKunde.Runde;', FAsked);
  Assert.AreEqual('An Cursorzeile heften|', Captions(mId), 'vor der Antwort');
  FAnswer([cFile, cNewFile]);
  Assert.AreEqual('Nach Runden.pas umziehen (TKunde.Runde)|An Cursorzeile heften|', Captions(mId));
  Run(mId, 0);
  Assert.AreEqual(cNewFile, FBook.Notes[0].FileName);
  Assert.AreEqual(LineOf(FTexts[cNewFile], cMethodLine), FBook.Notes[0].Line);
  Assert.IsFalse(FBook.Notes[0].Orphaned);
  Assert.AreEqual(1, FChanges);
end;

procedure TAtlasNoteActionsTests.OtherSignatureAndProjectAreNoTarget;
var
  mId: string;
begin
  mId := AddNote;
  FBook.OrphanFile(cFile);
  FTexts.Add(cNewFile, UnitText('Runden', 'Currency', True).Replace(cMethodLine, '  Result := X;'));
  FTexts.Add(cOtherFile, UnitText('Runden', 'Double', True));
  FActions.FindMoves(cProject, nil);
  FAnswer([cFile, cNewFile, cOtherFile, 'C:\Projekte\Fehlt.pas']);
  Assert.AreEqual('An Cursorzeile heften|', Captions(mId));
end;

procedure TAtlasNoteActionsTests.SeveralTargetsAreListed;
var
  mId: string;
begin
  mId := AddNote;
  FBook.OrphanFile(cFile);
  FTexts.Add(cNewFile, UnitText('Runden', 'Double', True));
  FTexts.Add('C:\Projekte\Alt\Runden.pas', UnitText('Runden', 'Double', True));
  FActions.FindMoves(cProject, nil);
  FAnswer([cNewFile, 'C:\Projekte\Alt\Runden.pas']);
  Assert.AreEqual('Nach Neu\Runden.pas umziehen (TKunde.Runde)|Nach Alt\Runden.pas umziehen (TKunde.Runde)|' +
    'An Cursorzeile heften|', Captions(mId));
end;

procedure TAtlasNoteActionsTests.WithoutServerOnlyMoveIsMissing;
var
  mId: string;
  mDone: Boolean;
begin
  FActions.Start(Base(False), FIde, Hooks);
  mId := AddNote;
  FBook.OrphanFile(cFile);
  mDone := False;
  FActions.FindMoves(cProject,
    procedure
    begin
      mDone := True;
    end);
  Assert.IsTrue(mDone);
  Assert.AreEqual('An Cursorzeile heften|', Captions(mId));
end;

procedure TAtlasNoteActionsTests.MoveWithoutServerSaysSo;
const
  cNotSearched = 'Der Atlas-Server läuft nicht, nach umgezogenen Methoden wurde nicht gesucht.';
var
  mStopped: TAtlasMarksBase;
begin
  AddNote;
  FBook.OrphanFile(cFile);
  FActions.Start(Base(False), FIde, Hooks);
  FActions.MoveOrphan;
  Assert.AreEqual(cNotSearched, FMessage, 'ohne Dienst');
  FMessage := '';
  mStopped := Base(True);
  mStopped.FindMethod :=
    function(const AMethod: string; const ADone: TProc<TArray<string>>): Boolean
    begin
      Result := False;
    end;
  FActions.Start(mStopped, FIde, Hooks);
  FActions.MoveOrphan;
  Assert.AreEqual(cNotSearched, FMessage, 'Sitzung läuft nicht');
  FActions.Start(Base(True), FIde, Hooks);
  FActions.MoveOrphan;
  FAnswer(nil);
  Assert.AreEqual('Keine verwaiste Notiz in Demo.dproj, deren Methode in einer anderen Unit steht.', FMessage);
end;

procedure TAtlasNoteActionsTests.AsksEachMethodOnce;
begin
  AddNote;
  AddNote;
  FBook.OrphanFile(cFile);
  // Notiz außerhalb einer Methode: nichts zu suchen.
  FBook.Add(cFile, TAtlasLineAnchors.Lines(FTexts[cFile]), 0, 'Kopf', 0);
  FBook.Notes[2].Orphaned := True;
  FBook.Notes[1].Method := 'TKunde.Andere';
  FActions.FindMoves(cProject, nil);
  Assert.AreEqual('TKunde.Runde;', FAsked, 'eine nach der anderen');
  FAnswer(nil);
  Assert.AreEqual('TKunde.Runde;TKunde.Andere;', FAsked);
  FAnswer(nil);
  Assert.AreEqual('TKunde.Runde;TKunde.Andere;', FAsked);
end;

procedure TAtlasNoteActionsTests.PaletteCommandsReportNothingToDo;
begin
  AddNote;
  FFake.Active(cFile, 0);
  FActions.ConfirmAtCursor;
  Assert.AreEqual('An dieser Zeile steht keine Notiz mit geänderter Zeile.', FMessage);
  FActions.PinOrphan;
  Assert.AreEqual('Keine verwaisten Notizen in Demo.dproj.', FMessage);
  FBook.OrphanFile(cFile);
  FActions.MoveOrphan;
  FAnswer(nil);
  Assert.AreEqual('Keine verwaiste Notiz in Demo.dproj, deren Methode in einer anderen Unit steht.', FMessage);
end;

procedure TAtlasNoteActionsTests.PaletteCommandsChooseNote;
begin
  AddNote;
  FBook.OrphanFile(cFile);
  FTexts.Add(cNewFile, UnitText('Runden', 'Double', True));
  FFake.Active(cNewFile, 2);
  FActions.MoveOrphan;
  FAnswer([cNewFile]);
  Assert.AreEqual(1, Integer(Length(FFake.Picks)));
  Assert.AreEqual('Rundung', FFake.Picks[0].Caption);
  Assert.AreEqual('Nach Runden.pas umziehen (TKunde.Runde)', FFake.Picks[0].Description);
  FFake.Choose(0);
  Assert.IsFalse(FBook.Notes[0].Orphaned);
  FBook.OrphanFile(cNewFile);
  FActions.PinOrphan;
  FFake.Active(cFile, 5);
  FFake.Choose(0);
  Assert.AreEqual(2, FBook.Notes[0].Line, 'Zeile beim Aufruf, nicht bei der Auswahl');
  Assert.AreEqual(cNewFile, FBook.Notes[0].FileName);
end;

procedure TAtlasNoteActionsTests.ListSearchDoesNotStopTheCommand;
var
  mChoice: TProc<TArray<string>>;
  mId: string;
begin
  mId := AddNote;
  FBook.OrphanFile(cFile);
  FTexts.Add(cNewFile, UnitText('Runden', 'Double', True));
  FFake.Active(cFile, 2);
  FActions.MoveOrphan;
  mChoice := FAnswer;
  FActions.FindMoves(cProject, nil);
  FAnswer([cNewFile]);
  mChoice([cNewFile]);
  Assert.AreEqual(1, Integer(Length(FFake.Picks)), 'Auswahl des Befehls');
  Assert.AreEqual('Nach Runden.pas umziehen (TKunde.Runde)|An Cursorzeile heften|', Captions(mId), 'Liste einmal');
  mChoice := nil;
end;

procedure TAtlasNoteActionsTests.TypingOnTurnsTheChoiceIntoAMessage;
var
  mItems: TArray<IAtlasNotification>;
begin
  TAtlasNotificationCenter.ReleaseDefault;
  TAtlasNotificationCenter.DefaultCenter.Enabled := True;
  AddNote;
  FBook.OrphanFile(cFile);
  FTexts.Add(cNewFile, UnitText('Runden', 'Double', True));
  FFake.Active(cFile, 2);
  FActions.MoveOrphan;
  FFake.Active(cFile, 3);
  FAnswer([cNewFile]);
  Assert.AreEqual(0, Integer(Length(FFake.Picks)), 'nimmt keine Tasten an');
  mItems := TAtlasNotificationCenter.Default.Items(TAtlasNotificationSources.cNotes);
  Assert.AreEqual(1, Integer(Length(mItems)));
  TAtlasNotificationCenter.Default.RunAction(mItems[0].Id, 0);
  Assert.AreEqual(1, Integer(Length(FFake.Picks)), 'auf Knopfdruck');
  FFake.Choose(0);
  Assert.AreEqual(cNewFile, FBook.Notes[0].FileName);
  FFake.Picks := nil;
  FActions.Release;
  TAtlasNotificationCenter.Default.RunAction(mItems[0].Id, 0);
  Assert.AreEqual(0, Integer(Length(FFake.Picks)), 'nach dem Abmelden wirkungslos');
  mItems := nil;
end;

procedure TAtlasNoteActionsTests.CommandSearchIsLimited;
begin
  AddNote;
  AddNote;
  FBook.OrphanFile(cFile);
  FBook.Notes[1].Method := 'TKunde.Andere';
  FActions.MoveOrphan;
  Assert.AreEqual('Suche nach den Methoden der verwaisten Notizen in Demo.dproj …', FMessage);
  FNow := FNow + TAtlasIdeNoteActions.cChoiceMs;
  FAnswer(nil);
  Assert.AreEqual('TKunde.Runde;', FAsked, 'nicht weiter gefragt');
  Assert.AreEqual('Der Atlas-Server antwortet zu langsam, die Suche nach umgezogenen Methoden wurde abgebrochen.',
    FMessage);
end;

procedure TAtlasNoteActionsTests.AnswerAfterReleaseIsIgnored;
var
  mDone: Boolean;
  mAnswer: TProc<TArray<string>>;
begin
  AddNote;
  FBook.OrphanFile(cFile);
  mDone := False;
  FActions.FindMoves(cProject,
    procedure
    begin
      mDone := True;
    end);
  mAnswer := FAnswer;
  FActions.Release;
  mAnswer([cNewFile]);
  Assert.IsFalse(mDone);
  Assert.AreEqual('', Captions(FBook.Notes[0].Id));
  mAnswer := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNoteActionsTests);

end.
