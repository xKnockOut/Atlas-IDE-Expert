unit Atlas.IDE.VersionControl.Shelf.Internals.Patches.Tests;

// Beiseitegelegter Block als Patchdatei (#898): Hin und zurück mit allen Angaben, reine Löschung und Ergänzung,
// Leerzeilen, fremde und kaputte Dateien.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.Shelf.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasShelfPatchesTests = class
  private
    /// <summary>Schreibt AEntry für die Projektgruppe cGroup und liest ihn wieder.</summary>
    function RoundTrip(const AEntry: TAtlasShelfEntry): TAtlasShelfEntry;
  public
    [Test]
    procedure KeepsEveryField;
    [Test]
    procedure KeepsLinesThatLookLikeMarks;
    /// <summary>Die Kürzung steht nur da, wenn es sie gibt (#4305).</summary>
    [Test]
    procedure KeepsTruncation;
    [Test]
    procedure KeepsDeletionAndAddition;
    [Test]
    procedure FileIsAPatch;
    [Test]
    procedure NameStaysOnOneLine;
    [Test]
    procedure OtherGroupIsForeign;
    [Test]
    procedure RejectsForeignAndBrokenFiles;
    [Test]
    procedure AcceptsStrippedBlankContext;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.IDE.VersionControl.Shelf.Internals.Patches;

const
  cGroup = 'C:\Arbeit\Kasse  2\Kasse.groupproj';
  cFile = 'C:\Arbeit\Kasse  2\Source\Kasse.pas';

/// <summary>Eine Zeile ersetzt, je eine Zeile Umgebung.</summary>
function Sample: TAtlasShelfEntry;
begin
  Result := Default(TAtlasShelfEntry);
  Result.FileName := cFile;
  Result.Base := 'branch:develop';
  Result.Revision := '1a2b3c4';
  Result.Method := 'TKasse.Buchen';
  Result.Name := 'Rabatt: neu';
  Result.TakenAt := EncodeDateTime(2026, 12, 22, 6, 5, 4, 0);
  Result.Hunk.Line := 11;
  Result.Hunk.Before := ['begin'];
  Result.Hunk.OldLines := ['  Alt;'];
  Result.Hunk.NewLines := ['  Neu;', '', '  Mehr;'];
  Result.Hunk.After := ['', 'end;'];
end;

{ TAtlasShelfPatchesTests }

function TAtlasShelfPatchesTests.RoundTrip(const AEntry: TAtlasShelfEntry): TAtlasShelfEntry;
begin
  Assert.IsTrue(TAtlasShelfPatches.TryParse(TAtlasShelfPatches.ToText(AEntry, cGroup), cGroup, Result));
end;

procedure TAtlasShelfPatchesTests.KeepsEveryField;
var
  mEntry: TAtlasShelfEntry;
begin
  mEntry := RoundTrip(Sample);
  Assert.AreEqual('', mEntry.Id);
  Assert.AreEqual(cFile, mEntry.FileName);
  Assert.AreEqual('branch:develop', mEntry.Base);
  Assert.AreEqual('1a2b3c4', mEntry.Revision);
  Assert.AreEqual('TKasse.Buchen', mEntry.Method);
  Assert.AreEqual('Rabatt: neu', mEntry.Name);
  Assert.IsTrue(SameDateTime(Sample.TakenAt, mEntry.TakenAt));
  Assert.AreEqual(11, mEntry.Hunk.Line);
  Assert.AreEqual('begin', string.Join('|', mEntry.Hunk.Before));
  Assert.AreEqual('  Alt;', string.Join('|', mEntry.Hunk.OldLines));
  Assert.AreEqual('  Neu;||  Mehr;', string.Join('|', mEntry.Hunk.NewLines));
  Assert.AreEqual('|end;', string.Join('|', mEntry.Hunk.After));
end;

procedure TAtlasShelfPatchesTests.KeepsLinesThatLookLikeMarks;
var
  mEntry: TAtlasShelfEntry;
begin
  mEntry := Sample;
  mEntry.Hunk.Before := ['@@ -1 +1 @@', '--- a/x'];
  mEntry.Hunk.OldLines := ['- minus', '+ plus'];
  mEntry.Hunk.NewLines := ['@@ ', 'File: y'];
  mEntry := RoundTrip(mEntry);
  Assert.AreEqual('@@ -1 +1 @@|--- a/x', string.Join('|', mEntry.Hunk.Before));
  Assert.AreEqual('- minus|+ plus', string.Join('|', mEntry.Hunk.OldLines));
  Assert.AreEqual('@@ |File: y', string.Join('|', mEntry.Hunk.NewLines));
  Assert.AreEqual(cFile, mEntry.FileName);
end;

procedure TAtlasShelfPatchesTests.KeepsTruncation;
var
  mEntry: TAtlasShelfEntry;
begin
  mEntry := Sample;
  Assert.DoesNotContain(TAtlasShelfPatches.ToText(mEntry, cGroup), 'Truncated');
  Assert.IsFalse(RoundTrip(mEntry).Hunk.Truncated);
  mEntry.Hunk.Truncated := True;
  mEntry := RoundTrip(mEntry);
  Assert.IsTrue(mEntry.Hunk.Truncated);
  Assert.AreEqual('begin', string.Join('|', mEntry.Hunk.Before));
end;

procedure TAtlasShelfPatchesTests.KeepsDeletionAndAddition;
var
  mEntry: TAtlasShelfEntry;
begin
  mEntry := Sample;
  mEntry.Hunk.NewLines := nil;
  mEntry := RoundTrip(mEntry);
  Assert.IsTrue(mEntry.Hunk.NewLines = nil);
  Assert.AreEqual('  Alt;', string.Join('|', mEntry.Hunk.OldLines));
  mEntry := Sample;
  mEntry.Hunk.OldLines := nil;
  mEntry.Hunk.Before := nil;
  mEntry.Hunk.After := nil;
  mEntry := RoundTrip(mEntry);
  Assert.IsTrue((mEntry.Hunk.OldLines = nil) and (mEntry.Hunk.Before = nil) and (mEntry.Hunk.After = nil));
  Assert.AreEqual(3, Integer(Length(mEntry.Hunk.NewLines)));
end;

procedure TAtlasShelfPatchesTests.FileIsAPatch;
var
  mText: string;
begin
  mText := TAtlasShelfPatches.ToText(Sample, cGroup);
  Assert.IsTrue(mText.StartsWith('Atlas-Shelf: 1'#10));
  Assert.IsTrue(mText.EndsWith(' end;'#10));
  Assert.Contains(mText, #10#10'--- a/');
  Assert.Contains(mText, #10'@@ -11,4 +11,6 @@'#10' begin'#10'-  Alt;'#10'+  Neu;'#10);
  Assert.Contains(mText, #10'Line: 12'#10);
end;

procedure TAtlasShelfPatchesTests.NameStaysOnOneLine;
var
  mEntry: TAtlasShelfEntry;
begin
  mEntry := Sample;
  mEntry.Name := ' Rabatt'#13#10'File: x ';
  mEntry := RoundTrip(mEntry);
  Assert.AreEqual('Rabatt File: x', mEntry.Name);
  Assert.AreEqual(cFile, mEntry.FileName);
end;

procedure TAtlasShelfPatchesTests.OtherGroupIsForeign;
var
  mEntry: TAtlasShelfEntry;
  mText: string;
begin
  mText := TAtlasShelfPatches.ToText(Sample, cGroup);
  Assert.IsFalse(TAtlasShelfPatches.TryParse(mText, 'D:\Andere\Kasse.groupproj', mEntry));
  Assert.IsTrue(TAtlasShelfPatches.TryParse(mText, UpperCase(cGroup), mEntry));
end;

procedure TAtlasShelfPatchesTests.RejectsForeignAndBrokenFiles;
var
  mEntry: TAtlasShelfEntry;
  mText: string;
begin
  mText := TAtlasShelfPatches.ToText(Sample, cGroup);
  Assert.IsFalse(TAtlasShelfPatches.TryParse('', cGroup, mEntry));
  Assert.IsFalse(TAtlasShelfPatches.TryParse('--- a/x'#10'+++ b/x'#10'@@ -1 +1 @@'#10'-a'#10'+b'#10, '', mEntry));
  Assert.IsFalse(TAtlasShelfPatches.TryParse(Copy(mText, 1, Pos('@@', mText) - 1), cGroup, mEntry));
  Assert.IsFalse(TAtlasShelfPatches.TryParse(Copy(mText, 1, Pos('-  Alt', mText) - 1), cGroup, mEntry));
  Assert.IsFalse(TAtlasShelfPatches.TryParse(mText.Replace('File: ', 'Datei: '), cGroup, mEntry));
end;

procedure TAtlasShelfPatchesTests.AcceptsStrippedBlankContext;
var
  mEntry: TAtlasShelfEntry;
  mText: string;
begin
  // Manche Editoren entfernen Leerzeichen am Zeilenende: Aus der leeren Umgebungszeile wird eine leere Zeile.
  mText := TAtlasShelfPatches.ToText(Sample, cGroup).Replace(#10' '#10, #10#10).Replace(#10, #13#10);
  Assert.IsTrue(TAtlasShelfPatches.TryParse(mText, cGroup, mEntry));
  Assert.AreEqual('|end;', string.Join('|', mEntry.Hunk.After));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasShelfPatchesTests);

end.
