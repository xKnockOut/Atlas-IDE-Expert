unit Atlas.Common.Compiler.BulkFix.Tests;

// Tests für die sicheren Korrekturen über mehrere Dateien (#2631): nur Meldungen mit genau einer Korrektur, gleiche
// Änderungen einmal, Einfügungen an derselben Stelle hintereinander, Überlappendes bleibt übrig, neue Syntaxfehler
// verwerfen die Datei, die verschobene Zeile wird gezählt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCompilerBulkFixTests = class
  public
    [Test]
    procedure SafeFixesCoverSeveralFiles;
    [Test]
    procedure ChoiceNoFixAndUnreadableAreSkippedWithReason;
    [Test]
    procedure SameChangeCountsTwiceButAppliesOnce;
    [Test]
    procedure InsertionsAtTheSamePlaceFollowEachOther;
    [Test]
    procedure OverlappingChangeStaysForASecondRun;
    [Test]
    procedure NewSyntaxErrorsRejectTheFile;
    [Test]
    procedure ShiftedLineIsFoundAndCounted;
    [Test]
    procedure ScanOnlyListsSafeMessagesWithoutFiles;
    [Test]
    procedure SameFileInOtherSpellingIsOneFile;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Compiler.BulkFix;

const
  cFirst = 'Source/Eins.pas';
  cSecond = 'Source/Zwei.pas';
  cMissing = 'Source/Fehlt.pas';
  cUnit = 'unit A;'#10'interface'#10'uses'#10'  System.SysUtils;'#10'implementation'#10'end.'#10;
  cShifted = 'unit A;'#10'interface'#10'uses'#10'  System.SysUtils;'#10'implementation'#10'procedure P;'#10'begin'#10 +
    '  Alt.Load;'#10'end;'#10'end.'#10;

function Fix(const ATitle: string; const ARange: TTextRange; const AText: string): TCompilerSafeFix;
begin
  Result := Default(TCompilerSafeFix);
  Result.Title := ATitle;
  Result.Edits := [TTextEdit.Create(ARange, AText)];
  Result.Preferred := True;
end;

/// <summary>Port: H2443 setzt den Text der Meldung als Unit ans Ende der uses-Liste, E2003 'Multi' hat zwei
/// Korrekturen, E2003 'Alt' eine am Anfang der Zeile der Meldung, W9001/W9002 überlappende Ersetzungen,
/// W9003 bricht die Syntax, alles andere hat keine.</summary>
function FixesPort: TCompilerExplainFixes;
begin
  Result :=
    function(const AText: string; const AQuery: TCompilerFixQuery): TArray<TCompilerSafeFix>
    begin
      Result := nil;
      if AQuery.Code = 'H2443' then
      begin
        Result := [Fix('uses', TTextRange.Create(3, 17, 3, 17), ', ' + AQuery.Text)];
      end
      else if (AQuery.Code = 'E2003') and (AQuery.Text = 'Multi') then
      begin
        Result := [Fix('eins', TTextRange.Create(3, 17, 3, 17), ', A'), Fix('zwei', TTextRange.Create(3, 17, 3, 17),
          ', B')];
      end
      else if (AQuery.Code = 'E2003') and AQuery.Text.Contains('''Alt''') then
      begin
        Result := [Fix('Zeile', TTextRange.Create(AQuery.Line, 0, AQuery.Line, 0), '// ')];
      end
      else if AQuery.Code = 'W9001' then
      begin
        Result := [Fix('eins', TTextRange.Create(3, 10, 3, 16), 'XX')];
      end
      else if AQuery.Code = 'W9002' then
      begin
        Result := [Fix('zwei', TTextRange.Create(3, 12, 3, 17), 'YY')];
      end
      else if AQuery.Code = 'W9003' then
      begin
        Result := [Fix('kaputt', TTextRange.Create(3, 17, 3, 17), ' ) ( ;; begin end end')];
      end;
    end;
end;

function Reader: TDocumentReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := cUnit;
      Result := (AFileName = cFirst) or (AFileName = cSecond);
      if AFileName = 'Source/Schief.pas' then
      begin
        AText := cShifted;
        Result := True;
      end;
    end;
end;

function Message(const AFile, ACode, AText: string; ALine: Integer): TCompilerExplainMessage;
begin
  Result := Default(TCompilerExplainMessage);
  Result.FileName := AFile;
  Result.Code := ACode;
  Result.Text := AText;
  Result.Line := ALine;
end;

function Request(const AMessages: TArray<TCompilerExplainMessage>): TCompilerExplainRequest;
begin
  Result := TCompilerExplainRequest.Create(AMessages, TTextLanguage.German);
  Result.ReadText := Reader();
  Result.Fixes := FixesPort();
end;

function FileOf(const AResult: TCompilerBulkResult; const AName: string): TCompilerBulkFile;
var
  mFile: TCompilerBulkFile;
begin
  Result := Default(TCompilerBulkFile);
  for mFile in AResult.Files do
  begin
    if mFile.FileName = AName then
    begin
      Exit(mFile);
    end;
  end;
end;

procedure TCompilerBulkFixTests.SafeFixesCoverSeveralFiles;
var
  mResult: TCompilerBulkResult;
begin
  mResult := TCompilerBulkFix.Run(Request([Message(cFirst, 'H2443', 'System.Classes', 4),
    Message(cSecond, 'H2443', 'System.UITypes', 4)]), False);
  Assert.AreEqual(2, Integer(Length(mResult.Files)));
  Assert.AreEqual(2, Integer(Length(mResult.Safe)));
  Assert.AreEqual(1, FileOf(mResult, cFirst).Fixes);
  Assert.AreEqual('unit A;'#10'interface'#10'uses'#10'  System.SysUtils, System.Classes;'#10'implementation'#10'end.'#10,
    FileOf(mResult, cFirst).NewText);
  Assert.IsTrue(FileOf(mResult, cSecond).Changed);
  Assert.IsTrue(FileOf(mResult, cSecond).Diff.Contains('+  System.SysUtils, System.UITypes;'),
    FileOf(mResult, cSecond).Diff);
  Assert.AreEqual('H2443', FileOf(mResult, cFirst).Counts[0].Code);
end;

procedure TCompilerBulkFixTests.ChoiceNoFixAndUnreadableAreSkippedWithReason;
var
  mResult: TCompilerBulkResult;
begin
  mResult := TCompilerBulkFix.Run(Request([Message(cFirst, 'E2003', 'Multi', 4), Message(cFirst, 'E2010', 'x', 4),
    Message(cMissing, 'H2443', 'System.Classes', 4)]), False);
  Assert.AreEqual(0, Integer(Length(mResult.Files)), 'nichts Sicheres');
  Assert.AreEqual(3, Integer(Length(mResult.Skipped)));
  Assert.AreEqual(Ord(TCompilerBulkSkip.Choice), Ord(mResult.Skipped[0].Reason), 'zwei Korrekturen: Wahl im Editor');
  Assert.AreEqual(Ord(TCompilerBulkSkip.NoFix), Ord(mResult.Skipped[1].Reason));
  Assert.AreEqual(Ord(TCompilerBulkSkip.Unreadable), Ord(mResult.Skipped[2].Reason));
end;

procedure TCompilerBulkFixTests.SameChangeCountsTwiceButAppliesOnce;
var
  mResult: TCompilerBulkResult;
begin
  mResult := TCompilerBulkFix.Run(Request([Message(cFirst, 'H2443', 'System.Classes', 4),
    Message(cFirst, 'H2443', 'System.Classes', 4)]), False);
  Assert.AreEqual(2, FileOf(mResult, cFirst).Fixes);
  Assert.AreEqual(2, FileOf(mResult, cFirst).Counts[0].Count);
  Assert.AreEqual('unit A;'#10'interface'#10'uses'#10'  System.SysUtils, System.Classes;'#10'implementation'#10'end.'#10,
    FileOf(mResult, cFirst).NewText);
end;

procedure TCompilerBulkFixTests.InsertionsAtTheSamePlaceFollowEachOther;
var
  mResult: TCompilerBulkResult;
begin
  mResult := TCompilerBulkFix.Run(Request([Message(cFirst, 'H2443', 'System.Classes', 4),
    Message(cFirst, 'H2443', 'System.UITypes', 4)]), False);
  Assert.AreEqual(2, FileOf(mResult, cFirst).Fixes);
  Assert.AreEqual('unit A;'#10'interface'#10'uses'#10'  System.SysUtils, System.Classes, System.UITypes;'#10 +
    'implementation'#10'end.'#10, FileOf(mResult, cFirst).NewText);
end;

procedure TCompilerBulkFixTests.OverlappingChangeStaysForASecondRun;
var
  mResult: TCompilerBulkResult;
begin
  mResult := TCompilerBulkFix.Run(Request([Message(cFirst, 'W9001', 'a', 4), Message(cFirst, 'W9002', 'b', 4)]), False);
  Assert.AreEqual(1, FileOf(mResult, cFirst).Fixes);
  Assert.AreEqual(2, Integer(Length(mResult.Safe)), 'beide sind sicher');
  Assert.AreEqual(1, Integer(Length(mResult.Skipped)));
  Assert.AreEqual(Ord(TCompilerBulkSkip.Overlap), Ord(mResult.Skipped[0].Reason));
  Assert.AreEqual('W9002', mResult.Skipped[0].Message.Code);
end;

procedure TCompilerBulkFixTests.NewSyntaxErrorsRejectTheFile;
var
  mResult: TCompilerBulkResult;
begin
  mResult := TCompilerBulkFix.Run(Request([Message(cFirst, 'W9003', 'a', 4)]), False);
  Assert.IsTrue(FileOf(mResult, cFirst).Rejected);
  Assert.IsFalse(FileOf(mResult, cFirst).Changed);
  Assert.AreEqual(cUnit, FileOf(mResult, cFirst).NewText);
end;

procedure TCompilerBulkFixTests.ShiftedLineIsFoundAndCounted;
var
  mResult: TCompilerBulkResult;
begin
  // Die Meldung nennt Zeile 5, der Name steht inzwischen in Zeile 8.
  mResult := TCompilerBulkFix.Run(Request([Message('Source/Schief.pas', 'E2003', 'Undeclared identifier: ''Alt''', 5)]), False);
  Assert.AreEqual(1, FileOf(mResult, 'Source/Schief.pas').Moved);
  Assert.IsTrue(FileOf(mResult, 'Source/Schief.pas').NewText.Contains('begin'#10'//   Alt.Load;'),
    FileOf(mResult, 'Source/Schief.pas').NewText);
end;

procedure TCompilerBulkFixTests.ScanOnlyListsSafeMessagesWithoutFiles;
var
  mResult: TCompilerBulkResult;
begin
  mResult := TCompilerBulkFix.Run(Request([Message(cFirst, 'H2443', 'System.Classes', 4),
    Message(cFirst, 'E2003', 'Multi', 4)]), True);
  Assert.AreEqual(0, Integer(Length(mResult.Files)));
  Assert.AreEqual(1, Integer(Length(mResult.Safe)));
  Assert.AreEqual('H2443', mResult.Safe[0].Code);
  Assert.AreEqual(1, Integer(Length(mResult.Skipped)));
end;

procedure TCompilerBulkFixTests.SameFileInOtherSpellingIsOneFile;
var
  mResult: TCompilerBulkResult;
  mRequest: TCompilerExplainRequest;
begin
  mRequest := Request([Message('C:\A\Eins.pas', 'H2443', 'System.Classes', 4),
    Message('c:\a\eins.pas', 'H2443', 'System.UITypes', 4)]);
  mRequest.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := cUnit;
      Result := True;
    end;
  mResult := TCompilerBulkFix.Run(mRequest, False);
  Assert.AreEqual(1, Integer(Length(mResult.Files)));
  Assert.AreEqual('C:\A\Eins.pas', mResult.Files[0].FileName);
  Assert.AreEqual(2, mResult.Files[0].Fixes);
  Assert.IsTrue(mResult.Files[0].NewText.Contains('System.SysUtils, System.Classes, System.UITypes;'),
    mResult.Files[0].NewText);
end;

end.
