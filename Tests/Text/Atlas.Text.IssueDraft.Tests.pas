unit Atlas.Text.IssueDraft.Tests;

// Tests des Issue-Entwurfs aus einer Exception, einem Absturz- oder einem Leckbericht (#2643): Meldung und Titel
// bereinigen, eigene Rahmen wählen, Pfade und Namen anonymisieren, Markdown mit Stapel, Umgebung und Schritten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TIssueDraftTests = class
  public
    /// <summary>Adressen, Zahlen und Pfade werden zu „…“, Wörter mit Ziffern (Win32, TForm1, 12a) bleiben.</summary>
    [Test]
    procedure CleanMessageReplacesAddressesNumbersAndPaths;
    [Test]
    procedure TitleNamesClassOwnRoutineAndMessage;
    [Test]
    procedure TitleWithoutOwnFrameNamesClassAndMessage;
    [Test]
    procedure TitleIsShortened;
    /// <summary>Eine mehrzeilige Meldung steht im Titel in einer Zeile.</summary>
    [Test]
    procedure TitleIsOneLine;
    /// <summary>Ohne Klasse (JclDebug nennt sie nur in der Meldung) beginnt der Titel mit der Routine.</summary>
    [Test]
    procedure TitleWithoutClassStartsWithRoutine;
    /// <summary>Über die Map aufgelöste Routinen tragen die Unit davor; im Entwurf steht sie nur einmal.</summary>
    [Test]
    procedure RoutineDropsUnitPrefix;
    [Test]
    procedure OwnFramesSkipLibrariesAndAddressOnlyFrames;
    [Test]
    procedure OwnFramesFollowGivenFlags;
    [Test]
    procedure MarkdownListsOwnFramesAndFoldsFullStack;
    /// <summary>Ohne eigene Rahmen steht der volle Stapel offen da, nicht eingeklappt.</summary>
    [Test]
    procedure MarkdownWithoutOwnFramesShowsFullStack;
    [Test]
    procedure MarkdownAnonymizesPathsAndIdentity;
    /// <summary>Die Meldung steht als Code: „&lt;pfad&gt;“, „@name“ und „#12“ darin bleiben Text.</summary>
    [Test]
    procedure MarkdownKeepsMessageLiteral;
    /// <summary>Eine mehrzeilige Meldung steht als Codeblock, den ihr Text nicht schließen kann.</summary>
    [Test]
    procedure MarkdownFencesMultilineMessage;
    /// <summary>Generische Namen stehen als Code, sonst verschwände „&lt;T&gt;“.</summary>
    [Test]
    procedure MarkdownKeepsGenericNames;
    [Test]
    procedure MarkdownNamesEnvironmentAndSteps;
    /// <summary>Hinter dem Commit steht, wenn er nur der letzte lokale Build ist und ob der Änderungen enthielt.
    /// </summary>
    [Test]
    procedure EnvironmentQualifiesTheCommit;
    [Test]
    procedure MarkdownSkipsEmptyEnvironment;
    [Test]
    procedure MarkdownInEnglish;
    [Test]
    procedure LeakDraftNamesBlockCountAndCreator;
    /// <summary>Eigene Rahmen unter LinkRoot verweisen auf die Zeile im Repository; Umlaute und Leerzeichen im Pfad
    /// sind kodiert.</summary>
    [Test]
    procedure OwnFramesLinkIntoRepository;
    /// <summary>Ein Rahmen außerhalb von LinkRoot, ohne Zeile oder ohne LinkBase bleibt Text.</summary>
    [Test]
    procedure FramesOutsideRepositoryStayText;
    /// <summary>Eine geänderte Datei und alles in einem neuen Ordner bleibt Text, ihre Nachbarn nicht.</summary>
    [Test]
    procedure ChangedFilesStayText;
    /// <summary>Der Stapel für ein Formularfeld: Klasse, Meldung und Rahmen ohne Markdown.</summary>
    [Test]
    procedure StackTextIsPlainAndAnonymous;
    [Test]
    procedure StackTextOfLeakAndWithoutFrames;
    /// <summary>Details ist der Entwurf ohne die Vorlage für Schritte, für Formulare mit eigenen Feldern dafür.
    /// </summary>
    [Test]
    procedure DetailsLeaveOutSteps;
    /// <summary>Der Zaun eines Codeblocks ist länger als jede Reihe von Rückstrichen im Text.</summary>
    [Test]
    procedure FenceIsLongerThanBackticksInText;
    /// <summary>Code im Fließtext: Typparameter bleiben, Rückstriche und Zeilenumbrüche im Text stören nicht.
    /// </summary>
    [Test]
    procedure CodeSpanKeepsText;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.CrashReport,
  Atlas.Text.LeakReport.Contract,
  Atlas.Text.IssueDraft,
  Atlas.Tests.Files;

const
  cEllipsis = #$2026;

/// <summary>Eingabe aus dem eingecheckten madExcept-Bericht (Kunden.Liste, Main, Vcl.Forms, System, KERNEL32).
/// </summary>
function MadExceptInput: TIssueDraftInput;
begin
  Result := TIssueDraftInput.FromCrash(TCrashReports.Parse(TTestData.Fixture('CrashReports', 'madexcept.txt')));
end;

function Frame(const AUnitName, ARoutine: string; ALine: Integer): TCrashFrame;
begin
  Result := Default(TCrashFrame);
  Result.Address := $45A1B2;
  Result.Module := 'Kunden.exe';
  Result.UnitName := AUnitName;
  Result.Routine := ARoutine;
  Result.Line := ALine;
end;

procedure TIssueDraftTests.CleanMessageReplacesAddressesNumbersAndPaths;
begin
  Assert.AreEqual('Access violation at address ' + cEllipsis + ' in module ''Kunden.exe''. Read of address ' +
    cEllipsis + '.', TIssueDrafts.CleanMessage(
    'Access violation at address 0045A1B2 in module ''Kunden.exe''. Read of address 00000000.'));
  Assert.AreEqual('File ' + cEllipsis + ' not found (error ' + cEllipsis + ', ' + cEllipsis + ')',
    TIssueDrafts.CleanMessage('File C:\Users\anna\data.txt not found (error 32, $FF)'));
  Assert.AreEqual('Win32 TForm1 failed at ' + cEllipsis,
    TIssueDrafts.CleanMessage('Win32 TForm1 failed at 0x7FFE0000'));
end;

procedure TIssueDraftTests.TitleNamesClassOwnRoutineAndMessage;
begin
  Assert.AreEqual('EAccessViolation in TKundenListe.Lade: Access violation at address ' + cEllipsis +
    ' in module ''Kunden.exe''. Read of address ' + cEllipsis, TIssueDrafts.Title(MadExceptInput));
end;

procedure TIssueDraftTests.TitleWithoutOwnFrameNamesClassAndMessage;
var
  mInput: TIssueDraftInput;
begin
  mInput := Default(TIssueDraftInput);
  mInput.ExceptionClass := 'EConvertError';
  mInput.ExceptionMessage := '''12a'' is not a valid integer value';
  mInput.Frames := [Frame('System.SysUtils', 'StrToInt', 0)];
  Assert.AreEqual('EConvertError: ''12a'' is not a valid integer value', TIssueDrafts.Title(mInput));
end;

procedure TIssueDraftTests.TitleIsShortened;
var
  mInput: TIssueDraftInput;
  mTitle: string;
begin
  mInput := Default(TIssueDraftInput);
  mInput.ExceptionClass := 'EKunde';
  mInput.ExceptionMessage := StringOfChar('x', 300);
  mTitle := TIssueDrafts.Title(mInput);
  Assert.AreEqual(TIssueDrafts.cMaxTitleLength, Length(mTitle));
  Assert.IsTrue(mTitle.EndsWith(cEllipsis), mTitle);
end;

/// <summary>Exception EKunde mit der Meldung AMessage, ohne Rahmen.</summary>
function MessageInput(const AMessage: string): TIssueDraftInput;
begin
  Result := Default(TIssueDraftInput);
  Result.ExceptionClass := 'EKunde';
  Result.ExceptionMessage := AMessage;
end;

procedure TIssueDraftTests.TitleIsOneLine;
begin
  Assert.AreEqual('EKunde: Speichern fehlgeschlagen Datei gesperrt',
    TIssueDrafts.Title(MessageInput('Speichern fehlgeschlagen'#13#10'Datei gesperrt.')));
end;

procedure TIssueDraftTests.TitleWithoutClassStartsWithRoutine;
var
  mInput: TIssueDraftInput;
begin
  mInput := Default(TIssueDraftInput);
  mInput.ExceptionMessage := 'Exception EAccessViolation in module Kunden.exe';
  mInput.Frames := [Frame('Kunden.Liste', 'TKundenListe.Lade', 42)];
  Assert.AreEqual('TKundenListe.Lade: Exception EAccessViolation in module Kunden.exe', TIssueDrafts.Title(mInput));
end;

procedure TIssueDraftTests.RoutineDropsUnitPrefix;
var
  mInput: TIssueDraftInput;
  mDraft: TIssueDraft;
begin
  mInput := Default(TIssueDraftInput);
  mInput.ExceptionClass := 'EKunde';
  mInput.Frames := [Frame('Kunden.Liste', 'Kunden.Liste.TKundenListe.Lade', 42)];
  mDraft := TIssueDrafts.Build(mInput);
  Assert.AreEqual('EKunde in TKundenListe.Lade', mDraft.Title);
  Assert.Contains(mDraft.Markdown, '- `Kunden.Liste.pas:42` TKundenListe.Lade');
  Assert.Contains(mDraft.Markdown, '0045A1B2 Kunden.exe Kunden.Liste.pas:42 TKundenListe.Lade');
end;

procedure TIssueDraftTests.OwnFramesSkipLibrariesAndAddressOnlyFrames;
var
  mFrames: TArray<TCrashFrame>;
begin
  mFrames := TIssueDrafts.OwnFrames(MadExceptInput);
  Assert.AreEqual(2, Integer(Length(mFrames)));
  Assert.AreEqual('TKundenListe.Lade', mFrames[0].Routine);
  Assert.AreEqual('TMainForm.FormCreate', mFrames[1].Routine);
end;

procedure TIssueDraftTests.OwnFramesFollowGivenFlags;
var
  mInput: TIssueDraftInput;
  mFrames: TArray<TCrashFrame>;
begin
  mInput := MadExceptInput;
  mInput.Own := [False, True, False, False, False];
  mFrames := TIssueDrafts.OwnFrames(mInput);
  Assert.AreEqual(1, Integer(Length(mFrames)));
  Assert.AreEqual('TMainForm.FormCreate', mFrames[0].Routine);
end;

procedure TIssueDraftTests.MarkdownListsOwnFramesAndFoldsFullStack;
var
  mText: string;
begin
  mText := TIssueDrafts.Build(MadExceptInput).Markdown;
  Assert.Contains(mText, '**EAccessViolation**');
  Assert.Contains(mText, '- `Kunden.Liste.pas:42` TKundenListe.Lade');
  Assert.Contains(mText, '- `Main.pas:17` TMainForm.FormCreate');
  Assert.Contains(mText, '<details><summary>Voller Stapel (5 Rahmen)</summary>');
  Assert.Contains(mText, '0045A1B2 Kunden.exe Kunden.Liste.pas:42 TKundenListe.Lade');
  Assert.Contains(mText, '76B0F989 KERNEL32.DLL BaseThreadInitThunk');
end;

procedure TIssueDraftTests.MarkdownWithoutOwnFramesShowsFullStack;
var
  mInput: TIssueDraftInput;
  mText: string;
begin
  mInput := MadExceptInput;
  mInput.Own := [False, False, False, False, False];
  mText := TIssueDrafts.Build(mInput).Markdown;
  Assert.DoesNotContain(mText, '<details>');
  Assert.Contains(mText, '### Stapel');
  Assert.Contains(mText, '0045A1B2 Kunden.exe Kunden.Liste.pas:42 TKundenListe.Lade');
end;

procedure TIssueDraftTests.MarkdownAnonymizesPathsAndIdentity;
var
  mInput: TIssueDraftInput;
  mText: string;
begin
  mInput := Default(TIssueDraftInput);
  mInput.ExceptionClass := 'EFOpenError';
  mInput.ExceptionMessage := 'Cannot open file "C:\Users\anna\Kunden\daten.txt" on ANNA-PC';
  mInput.Frames := [Frame('Kunden.Daten', 'TDaten.Lade', 12)];
  mInput.Frames[0].FileName := 'C:\Users\anna\Kunden\Kunden.Daten.pas';
  mInput.Frames[0].Module := 'C:\Users\anna\Kunden\Kunden.exe';
  mInput.Identity := ['anna', 'ANNA-PC'];
  mText := TIssueDrafts.Build(mInput).Markdown;
  Assert.DoesNotContain(mText.ToLower, 'anna');
  Assert.DoesNotContain(mText, 'C:\');
  Assert.Contains(mText, '`Kunden.Daten.pas:12` TDaten.Lade');
  Assert.Contains(mText, '0045A1B2 Kunden.exe Kunden.Daten.pas:12 TDaten.Lade');
end;

procedure TIssueDraftTests.MarkdownKeepsMessageLiteral;
begin
  Assert.AreEqual('**EKunde**: `Cannot open file "<pfad>"`',
    TIssueDrafts.Details(MessageInput('Cannot open file "C:\Kunden\daten.txt"')));
  Assert.AreEqual('**EKunde**: ``@anna `x` #12 fehlt``', TIssueDrafts.Details(MessageInput('@anna `x` #12 fehlt')));
  Assert.AreEqual('**EKunde**: `` `x` ``', TIssueDrafts.Details(MessageInput('`x`')), 'Backtick am Rand');
  Assert.AreEqual('**EKunde**', TIssueDrafts.Details(MessageInput('')));
end;

procedure TIssueDraftTests.MarkdownFencesMultilineMessage;
begin
  Assert.AreEqual('**EKunde**:' + sLineBreak + '```text' + sLineBreak + 'Speichern *fehlgeschlagen*' + sLineBreak +
    '` ` `' + sLineBreak + '<b>gesperrt</b>' + sLineBreak + '```',
    TIssueDrafts.Details(MessageInput('Speichern *fehlgeschlagen*'#10'```'#10'<b>gesperrt</b>')));
end;

procedure TIssueDraftTests.MarkdownKeepsGenericNames;
var
  mInput: TIssueDraftInput;
begin
  mInput := Default(TIssueDraftInput);
  mInput.LeakName := 'TListe<T>';
  mInput.LeakCount := 3;
  mInput.Frames := [Frame('Kunden.Liste', 'TListe<T>.Lade', 42)];
  Assert.Contains(TIssueDrafts.Details(mInput), '**Speicherleck: `TListe<T>` (3' + #$00D7 + ')**');
  Assert.Contains(TIssueDrafts.Details(mInput), '- `Kunden.Liste.pas:42` `TListe<T>.Lade`');
  Assert.IsTrue(TIssueDrafts.StackText(mInput).StartsWith('Speicherleck: TListe<T> (3' + #$00D7 + ')'));
  Assert.AreEqual('Speicherleck: TListe<T> (3' + #$00D7 + ') in TListe<T>.Lade', TIssueDrafts.Title(mInput));
end;

procedure TIssueDraftTests.MarkdownNamesEnvironmentAndSteps;
var
  mInput: TIssueDraftInput;
  mText: string;
begin
  mInput := MadExceptInput;
  mInput.AtlasVersion := '2.6.0';
  mInput.DelphiVersion := 'Delphi 13.0';
  mInput.Platform := 'Win32';
  mInput.Branch := 'main';
  mInput.Commit := '1a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6d7e8f9a0b';
  mText := TIssueDrafts.Build(mInput).Markdown;
  Assert.Contains(mText, 'Atlas 2.6.0 ' + #$00B7 + ' Delphi 13.0 Win32 ' + #$00B7 + ' main ' + #$00B7 + ' 1a2b3c4d' +
    sLineBreak);
  Assert.Contains(mText, '## Schritte' + sLineBreak + '1. ' + cEllipsis);
  Assert.Contains(mText, '## Erwartet');
  Assert.Contains(mText, '## Tats' + #$00E4 + 'chlich');
end;

procedure TIssueDraftTests.EnvironmentQualifiesTheCommit;
var
  mInput: TIssueDraftInput;
begin
  mInput := Default(TIssueDraftInput);
  mInput.LastBuild := True;
  mInput.Dirty := True;
  Assert.AreEqual('', TIssueDrafts.Environment(mInput), 'ohne Commit');
  mInput.Commit := '1a2b3c4d5e';
  Assert.AreEqual('1a2b3c4d (letzter lokaler Build, geändert)', TIssueDrafts.Environment(mInput));
  mInput.English := True;
  Assert.AreEqual('1a2b3c4d (last local build, modified)', TIssueDrafts.Environment(mInput));
  mInput.Dirty := False;
  Assert.AreEqual('1a2b3c4d (last local build)', TIssueDrafts.Environment(mInput));
end;

procedure TIssueDraftTests.MarkdownSkipsEmptyEnvironment;
var
  mInput: TIssueDraftInput;
  mText: string;
begin
  mInput := MadExceptInput;
  mInput.Branch := 'main';
  mText := TIssueDrafts.Build(mInput).Markdown;
  Assert.Contains(mText, sLineBreak + 'main' + sLineBreak);
  Assert.DoesNotContain(mText, 'Atlas ');
end;

procedure TIssueDraftTests.MarkdownInEnglish;
var
  mInput: TIssueDraftInput;
  mText: string;
begin
  mInput := MadExceptInput;
  mInput.English := True;
  mText := TIssueDrafts.Build(mInput).Markdown;
  Assert.Contains(mText, '<details><summary>Full stack (5 frames)</summary>');
  Assert.Contains(mText, '## Steps');
  Assert.Contains(mText, '## Expected');
  Assert.Contains(mText, '## Actual');
end;

procedure TIssueDraftTests.LeakDraftNamesBlockCountAndCreator;
var
  mGroup: TLeakGroup;
  mFrame: TLeakFrame;
  mDraft: TIssueDraft;
begin
  mGroup := Default(TLeakGroup);
  mGroup.Name := 'TKunde';
  mGroup.Count := 3;
  mFrame := Default(TLeakFrame);
  mFrame.UnitName := 'System';
  mFrame.Routine := '@GetMem';
  mGroup.Frames := [mFrame];
  mFrame.UnitName := 'Kunden.Modul';
  mFrame.Routine := 'TKundenModul.Start';
  mFrame.Line := 88;
  mGroup.Frames := mGroup.Frames + [mFrame];
  mDraft := TIssueDrafts.Build(TIssueDraftInput.FromLeak(mGroup));
  Assert.AreEqual('Speicherleck: TKunde (3' + #$00D7 + ') in TKundenModul.Start', mDraft.Title);
  Assert.Contains(mDraft.Markdown, '- `Kunden.Modul.pas:88` TKundenModul.Start');
end;

/// <summary>Eingabe mit einem Rahmen in AFileName, Zeile ALine, und dem Repository C:\Repo.</summary>
function LinkedInput(const AFileName: string; ALine: Integer): TIssueDraftInput;
begin
  Result := Default(TIssueDraftInput);
  Result.ExceptionClass := 'EKunde';
  Result.Frames := [Frame('Kunden.Liste', 'TKundenListe.Lade', ALine)];
  Result.Frames[0].FileName := AFileName;
  Result.LinkRoot := 'C:\Repo\';
  Result.LinkBase := 'https://github.com/o/r/blob/1a2b3c4d/';
end;

procedure TIssueDraftTests.OwnFramesLinkIntoRepository;
var
  mText: string;
begin
  mText := TIssueDrafts.Build(LinkedInput('c:\repo\Src\Gr' + #$00F6 + #$00DF + 'e 1\Kunden.Liste.pas', 42)).Markdown;
  Assert.Contains(mText, '- [`Kunden.Liste.pas:42`](https://github.com/o/r/blob/1a2b3c4d/Src/Gr%C3%B6%C3%9Fe%201/' +
    'Kunden.Liste.pas#L42) TKundenListe.Lade');
  Assert.Contains(mText, '0045A1B2 Kunden.exe Kunden.Liste.pas:42 TKundenListe.Lade');
end;

procedure TIssueDraftTests.FramesOutsideRepositoryStayText;
const
  cPlain = '- `Kunden.Liste.pas:42` TKundenListe.Lade';
var
  mInput: TIssueDraftInput;
begin
  Assert.Contains(TIssueDrafts.Build(LinkedInput('C:\Repository\Kunden.Liste.pas', 42)).Markdown, cPlain);
  Assert.Contains(TIssueDrafts.Build(LinkedInput('', 42)).Markdown, cPlain);
  Assert.Contains(TIssueDrafts.Build(LinkedInput('C:\Repo\Kunden.Liste.pas', 0)).Markdown,
    '- `Kunden.Liste.pas` TKundenListe.Lade');
  mInput := LinkedInput('C:\Repo\Kunden.Liste.pas', 42);
  mInput.LinkBase := '';
  Assert.Contains(TIssueDrafts.Build(mInput).Markdown, cPlain);
  mInput := LinkedInput('C:\Repo\Kunden.Liste.pas', 42);
  mInput.LinkRoot := '';
  Assert.Contains(TIssueDrafts.Build(mInput).Markdown, cPlain);
end;

procedure TIssueDraftTests.ChangedFilesStayText;
const
  cPlain = '- `Kunden.Liste.pas:42` TKundenListe.Lade';
var
  mInput: TIssueDraftInput;
begin
  mInput := LinkedInput('C:\Repo\Src\Kunden.Liste.pas', 42);
  mInput.Unlinked := TArray<string>.Create('C:\Repo\Src\Kunden.pas', 'c:/repo/src/kunden.liste.pas');
  Assert.Contains(TIssueDrafts.Build(mInput).Markdown, cPlain);
  mInput.Unlinked := TArray<string>.Create('C:\Repo\Src\');
  Assert.Contains(TIssueDrafts.Build(mInput).Markdown, cPlain, 'neuer Ordner');
  mInput.Unlinked := TArray<string>.Create('C:\Repo\Src\Kunden', 'C:\Repo\Src\Kunden.Liste.dfm');
  Assert.DoesNotContain(TIssueDrafts.Build(mInput).Markdown, cPlain);
end;

procedure TIssueDraftTests.StackTextIsPlainAndAnonymous;
var
  mInput: TIssueDraftInput;
begin
  mInput := LinkedInput('C:\Repo\Kunden.Liste.pas', 42);
  mInput.ExceptionMessage := 'Cannot open file "C:\Users\anna\daten.txt"';
  mInput.Identity := ['anna'];
  Assert.AreEqual('EKunde: Cannot open file "<pfad>"' + sLineBreak +
    '0045A1B2 Kunden.exe Kunden.Liste.pas:42 TKundenListe.Lade', TIssueDrafts.StackText(mInput));
end;

procedure TIssueDraftTests.StackTextOfLeakAndWithoutFrames;
var
  mInput: TIssueDraftInput;
begin
  mInput := Default(TIssueDraftInput);
  mInput.LeakName := 'TKunde';
  mInput.LeakCount := 3;
  Assert.AreEqual('Speicherleck: TKunde (3' + #$00D7 + ')', TIssueDrafts.StackText(mInput));
  Assert.AreEqual('', TIssueDrafts.StackText(Default(TIssueDraftInput)));
end;

procedure TIssueDraftTests.DetailsLeaveOutSteps;
var
  mInput: TIssueDraftInput;
begin
  mInput := MadExceptInput;
  mInput.Branch := 'main';
  Assert.DoesNotContain(TIssueDrafts.Details(mInput), '## Schritte');
  Assert.Contains(TIssueDrafts.Details(mInput), '**EAccessViolation**');
  Assert.IsTrue(TIssueDrafts.Details(mInput).EndsWith('main'), 'ohne Leerzeilen am Ende');
  Assert.IsTrue(TIssueDrafts.Build(mInput).Markdown.StartsWith(TIssueDrafts.Details(mInput) + sLineBreak + sLineBreak +
    '## Schritte'));
end;

procedure TIssueDraftTests.FenceIsLongerThanBackticksInText;
begin
  Assert.AreEqual('```', TIssueDrafts.Fence(''));
  Assert.AreEqual('```', TIssueDrafts.Fence('a ``b`` c'));
  Assert.AreEqual('`````', TIssueDrafts.Fence('a ```` b'));
end;

procedure TIssueDraftTests.CodeSpanKeepsText;
begin
  Assert.AreEqual('`TListe<TKunde>`', TIssueDrafts.CodeSpan('TListe<TKunde>'));
  Assert.AreEqual('`` a`b` ``', TIssueDrafts.CodeSpan('a`b`'));
  Assert.AreEqual('```a``b`c```', TIssueDrafts.CodeSpan('a``b`c'));
  Assert.AreEqual('`a b c`', TIssueDrafts.CodeSpan('a'#13#10'b'#10'c'));
  Assert.AreEqual('', TIssueDrafts.CodeSpan(''));
end;

initialization
  TDUnitX.RegisterTestFixture(TIssueDraftTests);

end.
