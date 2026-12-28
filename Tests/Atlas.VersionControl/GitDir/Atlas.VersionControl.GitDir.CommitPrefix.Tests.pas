unit Atlas.VersionControl.GitDir.CommitPrefix.Tests;

// Tests des Commit-Präfixes für den Git-Hook prepare-commit-msg (#765, #3092): Skript mit Marke und LF, eigener
// und fremder Hook, Pfade und Bytes ohne BOM. Anlegen und Schreiben über den Dateizugriff des Trackers prüft
// Atlas.IDE.Tracker.Issues.Providers.Tests (TAtlasCommitHookTests).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasCommitPrefixTests = class
  public
    [Test]
    procedure ScriptHasMarkerAndUnixLineEnds;
    [Test]
    procedure ScriptReadsPrefixFile;
    [Test]
    procedure FilesLieInTheirFolders;
    [Test]
    procedure EncodeWritesUtf8WithoutBom;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.GitDir.CommitPrefix;

{ TAtlasCommitPrefixTests }

procedure TAtlasCommitPrefixTests.ScriptHasMarkerAndUnixLineEnds;
var
  mScript: string;
begin
  mScript := TAtlasCommitPrefix.Script(False);
  Assert.IsTrue(mScript.StartsWith('#!/bin/sh' + #10 + TAtlasCommitPrefix.cMarker + #10));
  Assert.IsTrue(Pos('# Von Atlas angelegt', mScript) > 0, 'Kommentar deutsch');
  Assert.IsTrue(Pos('# Created by Atlas', TAtlasCommitPrefix.Script(True)) > 0, 'Kommentar englisch');
  Assert.IsTrue(TAtlasCommitPrefix.IsOwn(TAtlasCommitPrefix.Script(True)), 'englischer Hook ist auch der eigene');
  Assert.AreEqual(0, Pos(#13, mScript), 'sh verträgt kein CR');
  Assert.IsTrue(Pos('merge|squash|commit) exit 0', mScript) > 0, 'Merge, Squash und Amend bleiben');
  Assert.IsTrue(TAtlasCommitPrefix.IsOwn(mScript));
  Assert.IsFalse(TAtlasCommitPrefix.IsOwn('#!/bin/sh' + #10 + 'npx husky'));
end;

procedure TAtlasCommitPrefixTests.ScriptReadsPrefixFile;
begin
  Assert.IsTrue(Pos('file="$dir/' + TAtlasCommitPrefix.cFileName + '"', TAtlasCommitPrefix.Script(False)) > 0);
end;

procedure TAtlasCommitPrefixTests.FilesLieInTheirFolders;
begin
  Assert.AreEqual(IncludeTrailingPathDelimiter('hooks') + 'prepare-commit-msg', TAtlasCommitPrefix.HookFile('hooks'));
  Assert.AreEqual(IncludeTrailingPathDelimiter('git') + 'atlas-commit-prefix', TAtlasCommitPrefix.FileOf('git'));
end;

procedure TAtlasCommitPrefixTests.EncodeWritesUtf8WithoutBom;
var
  mBytes: TBytes;
begin
  mBytes := TAtlasCommitPrefix.Encode('Ä ');
  Assert.AreEqual(3, Integer(Length(mBytes)), 'zwei Bytes für Ä, eins für das Leerzeichen, kein BOM');
  Assert.AreEqual($C3, Integer(mBytes[0]));
end;

end.
