unit Atlas.IDE.Build.Snapshots.Internals.Answers.Tests;

// „Was hat den Build kaputt gemacht?“ (#555), Auswertung ohne IDE: Dateien mit Fehlern einmal je Datei, Änderungen mit
// Fehlern zuerst, Kurzliste für die Meldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasSnapshotAnswersTests = class
  public
    [Setup]
    procedure SetUp;
    [Test]
    procedure ErrorFilesAreCollectedOnce;
    [Test]
    procedure SummaryShortensTheList;
    [Test]
    procedure ReadChangesPutsFilesWithErrorsFirstAndKeepsTheOrder;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Build.Snapshots.Contract,
  Atlas.IDE.Build.Snapshots.Internals.Answers;

function Failure(const AFile: string): TArray<TAtlasCompilerMessage>;
begin
  SetLength(Result, 2);
  Result[0] := Default(TAtlasCompilerMessage);
  Result[0].FileName := AFile;
  Result[0].Severity := TAtlasCompilerSeverity.Error;
  Result[1] := Default(TAtlasCompilerMessage);
  Result[1].FileName := 'C:\P\Other.pas';
  Result[1].Severity := TAtlasCompilerSeverity.Warning;
end;

{ TAtlasSnapshotAnswersTests }

procedure TAtlasSnapshotAnswersTests.SetUp;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasSnapshotAnswersTests.ErrorFilesAreCollectedOnce;
var
  mMessages: TArray<TAtlasCompilerMessage>;
  mFiles: TArray<string>;
begin
  mMessages := Failure('C:\P\Core.pas') + Failure('c:/p/core.pas');
  mMessages[2].Severity := TAtlasCompilerSeverity.Fatal;
  mFiles := TAtlasSnapshotAnswers.ErrorFiles(mMessages);
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.AreEqual('C:\P\Core.pas', mFiles[0]);
  mFiles := nil;
  mMessages := nil;
end;

procedure TAtlasSnapshotAnswersTests.SummaryShortensTheList;
var
  mChanges: TArray<TAtlasSnapshotChange>;
  mIndex: Integer;
begin
  SetLength(mChanges, 4);
  for mIndex := 0 to 3 do
  begin
    mChanges[mIndex].Kind := TAtlasSnapshotKind.Changed;
    mChanges[mIndex].FileName := 'C:\P\U' + IntToStr(mIndex) + '.pas';
    mChanges[mIndex].HasError := mIndex = 0;
  end;
  Assert.AreEqual('U0.pas (Fehler), U1.pas, … und 2 weitere', TAtlasSnapshotAnswers.Summary(mChanges, 2));
  mChanges := nil;
end;

procedure TAtlasSnapshotAnswersTests.ReadChangesPutsFilesWithErrorsFirstAndKeepsTheOrder;
var
  mRoot: TJSONObject;
  mChanges: TArray<TAtlasSnapshotChange>;
begin
  mRoot := TJsonRead.ParseObject('{"changes":[{"kind":"added","file":"C:\\P\\A.pas"},' +
    '{"kind":"removed","file":"C:\\P\\B.pas"},{"kind":"changed","file":"C:\\P\\C.pas"}]}');
  try
    mChanges := TAtlasSnapshotAnswers.ReadChanges(mRoot, ['c:/p/c.pas']);
  finally
    mRoot.Free;
  end;
  Assert.AreEqual(3, Integer(Length(mChanges)));
  Assert.AreEqual('C:\P\C.pas', mChanges[0].FileName);
  Assert.IsTrue(mChanges[0].HasError);
  Assert.AreEqual('C:\P\A.pas', mChanges[1].FileName);
  Assert.IsTrue(mChanges[1].Kind = TAtlasSnapshotKind.Added);
  Assert.IsTrue(mChanges[2].Kind = TAtlasSnapshotKind.Removed);
  Assert.IsFalse(mChanges[2].HasError);
  mChanges := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSnapshotAnswersTests);

end.
