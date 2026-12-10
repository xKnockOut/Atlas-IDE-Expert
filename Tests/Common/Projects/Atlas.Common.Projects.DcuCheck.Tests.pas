unit Atlas.Common.Projects.DcuCheck.Tests;

// Veraltete, doppelte und fremde .dcu (#552) gegen ein Dateisystem im Speicher: ohne Platte, ohne IDE.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Common.Projects.DcuCheck;

type
  [TestFixture]
  TDcuCheckTests = class
  private
    FFiles: TDictionary<string, TArray<TDcuListing>>;
    FHeaders: TDictionary<string, TBytes>;
    FInput: TDcuCheckInput;
    procedure Put(const AFolder, AName: string; AStamp: TDateTime; const AHeader: TBytes);
    function Run: TDcuCheckResult;
    function OfKind(const AResult: TDcuCheckResult; AKind: TDcuFindingKind): TArray<TDcuFinding>;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SameUnitInTwoSearchFoldersIsDuplicate;
    [Test]
    procedure DuplicateKeepsTheCopyInTheOutputFolder;
    [Test]
    procedure DuplicateKeepsTheNewestCopyWithoutOutput;
    [Test]
    procedure DuplicateNeverOffersTheInstallCopy;
    [Test]
    procedure UnitOnlyInInstallFolderIsNotReported;
    [Test]
    procedure DuplicateWithinInstallFoldersIsNotReported;
    [Test]
    procedure DcuOlderThanSourceIsStale;
    [Test]
    procedure DcuNewerThanSourceIsNotStale;
    [Test]
    procedure DcuWithinToleranceIsNotStale;
    [Test]
    procedure DcuInOutputFolderIsNeverStale;
    [Test]
    procedure SourceInTheFolderOfTheDcuIsPreferred;
    [Test]
    procedure DifferentHeaderIsForeignVersion;
    [Test]
    procedure ForeignInOutputFolderIsRemovable;
    [Test]
    procedure TooFewReferenceFilesSkipTheHeaderCheck;
    [Test]
    procedure InconsistentReferenceSkipsTheHeaderCheck;
    [Test]
    procedure UnreadableHeaderIsNotForeign;
    [Test]
    procedure UnitsFilterRestrictsTheCheck;
    [Test]
    procedure RepeatedFolderIsScannedOnce;
    [Test]
    procedure FindingsAreOrderedByUnitAndKind;
    [Test]
    procedure IsUnderTakesWholeFolderNamesAndBothSeparators;
  end;

implementation

const
  cInstall = 'C:\Delphi\37.0';
  cRtl = 'C:\Delphi\37.0\lib\win32\release';
  cRtlDebug = 'C:\Delphi\37.0\lib\win32\debug';
  cOut = 'C:\Work\App\Win32\Debug';
  cLibA = 'C:\Libs\A';
  cLibB = 'C:\Libs\B';
  cNew = 45000.5;
  cOld = 44000.5;

function Head(const AText: string): TBytes;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(AText));
  for mIndex := 1 to Length(AText) do
  begin
    Result[mIndex - 1] := Ord(AText[mIndex]);
  end;
end;

procedure TDcuCheckTests.SetUp;
begin
  FFiles := TDictionary<string, TArray<TDcuListing>>.Create;
  FHeaders := TDictionary<string, TBytes>.Create;
  FInput := Default(TDcuCheckInput);
  FInput.InstallFolder := cInstall;
  FInput.OutputFolder := cOut;
  FInput.SearchFolders := [cLibA, cLibB];
  FInput.LibraryFolders := [cRtl];
end;

procedure TDcuCheckTests.TearDown;
begin
  FHeaders.Free;
  FFiles.Free;
  FInput := Default(TDcuCheckInput);
end;

procedure TDcuCheckTests.Put(const AFolder, AName: string; AStamp: TDateTime; const AHeader: TBytes);
var
  mListing: TDcuListing;
  mFiles: TArray<TDcuListing>;
begin
  mListing.Name := AName;
  mListing.Stamp := AStamp;
  if not FFiles.TryGetValue(LowerCase(AFolder), mFiles) then
  begin
    mFiles := nil;
  end;
  FFiles.AddOrSetValue(LowerCase(AFolder), mFiles + [mListing]);
  if Length(AHeader) > 0 then
  begin
    FHeaders.AddOrSetValue(LowerCase(AFolder + '\' + AName), AHeader);
  end;
end;

function TDcuCheckTests.Run: TDcuCheckResult;
begin
  Result := TDcuCheck.Run(FInput,
    function(const AFolder: string): TArray<TDcuListing>
    begin
      if not FFiles.TryGetValue(LowerCase(AFolder), Result) then
      begin
        Result := nil;
      end;
    end,
    function(const AFileName: string; ACount: Integer): TBytes
    begin
      if not FHeaders.TryGetValue(LowerCase(AFileName), Result) then
      begin
        Result := nil;
      end;
    end);
end;

function TDcuCheckTests.OfKind(const AResult: TDcuCheckResult; AKind: TDcuFindingKind): TArray<TDcuFinding>;
var
  mFinding: TDcuFinding;
begin
  Result := nil;
  for mFinding in AResult.Findings do
  begin
    if mFinding.Kind = AKind then
    begin
      Result := Result + [mFinding];
    end;
  end;
end;

procedure TDcuCheckTests.SameUnitInTwoSearchFoldersIsDuplicate;
var
  mFound: TArray<TDcuFinding>;
begin
  Put(cLibA, 'Foo.Bar.dcu', cOld, nil);
  Put(cLibB, 'Foo.Bar.dcu', cNew, nil);
  mFound := OfKind(Run, TDcuFindingKind.Duplicate);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Foo.Bar', mFound[0].UnitName);
  Assert.AreEqual(2, Integer(Length(mFound[0].Files)));
end;

procedure TDcuCheckTests.DuplicateKeepsTheCopyInTheOutputFolder;
var
  mFound: TArray<TDcuFinding>;
begin
  Put(cOut, 'Foo.dcu', cOld, nil);
  Put(cLibA, 'Foo.dcu', cNew, nil);
  mFound := OfKind(Run, TDcuFindingKind.Duplicate);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(Ord(TDcuFolderRole.Output), Ord(mFound[0].Files[0].Role));
  Assert.IsFalse(mFound[0].Files[0].Removable, 'Ausgabeordner bleibt');
  Assert.IsTrue(mFound[0].Files[1].Removable, 'Kopie im Suchpfad ist abholbar');
end;

procedure TDcuCheckTests.DuplicateKeepsTheNewestCopyWithoutOutput;
var
  mFound: TArray<TDcuFinding>;
begin
  Put(cLibA, 'Foo.dcu', cOld, nil);
  Put(cLibB, 'Foo.dcu', cNew, nil);
  mFound := OfKind(Run, TDcuFindingKind.Duplicate);
  Assert.IsTrue(mFound[0].Files[0].Removable, 'ältere Kopie ist abholbar');
  Assert.IsFalse(mFound[0].Files[1].Removable, 'neueste bleibt');
end;

procedure TDcuCheckTests.DuplicateNeverOffersTheInstallCopy;
var
  mFound: TArray<TDcuFinding>;
  mFile: TDcuFile;
begin
  Put(cRtl, 'System.Foo.dcu', cOld, nil);
  Put(cLibA, 'System.Foo.dcu', cNew, nil);
  mFound := OfKind(Run, TDcuFindingKind.Duplicate);
  Assert.AreEqual(1, Integer(Length(mFound)));
  for mFile in mFound[0].Files do
  begin
    if mFile.Role = TDcuFolderRole.Install then
    begin
      Assert.IsFalse(mFile.Removable, 'Installationsordner wird nie angeboten');
    end
    else
    begin
      Assert.IsTrue(mFile.Removable, 'die Kopie neben dem Installationsstand ist abholbar');
    end;
  end;
end;

procedure TDcuCheckTests.UnitOnlyInInstallFolderIsNotReported;
begin
  Put(cRtl, 'System.dcu', cOld, nil);
  Put(cRtl, 'System.pas', cNew, nil);
  Assert.AreEqual(0, Integer(Length(Run.Findings)));
end;

procedure TDcuCheckTests.DuplicateWithinInstallFoldersIsNotReported;
begin
  FInput.LibraryFolders := [cRtl, cRtlDebug];
  Put(cRtl, 'System.Foo.dcu', cOld, nil);
  Put(cRtlDebug, 'System.Foo.dcu', cNew, nil);
  Assert.AreEqual(0, Integer(Length(OfKind(Run, TDcuFindingKind.Duplicate))));
end;

procedure TDcuCheckTests.DcuOlderThanSourceIsStale;
var
  mFound: TArray<TDcuFinding>;
begin
  Put(cLibA, 'Foo.dcu', cOld, nil);
  Put(cLibA, 'Foo.pas', cNew, nil);
  mFound := OfKind(Run, TDcuFindingKind.Stale);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.IsTrue(mFound[0].Files[0].Removable);
  Assert.IsTrue(mFound[0].Source.EndsWith('Foo.pas'));
  Assert.IsTrue(mFound[0].SourceStamp > mFound[0].Files[0].Stamp);
end;

procedure TDcuCheckTests.DcuNewerThanSourceIsNotStale;
begin
  Put(cLibA, 'Foo.dcu', cNew, nil);
  Put(cLibA, 'Foo.pas', cOld, nil);
  Assert.AreEqual(0, Integer(Length(OfKind(Run, TDcuFindingKind.Stale))));
end;

procedure TDcuCheckTests.DcuWithinToleranceIsNotStale;
begin
  Put(cLibA, 'Foo.dcu', cOld, nil);
  Put(cLibA, 'Foo.pas', cOld + 1 / 86400, nil);
  Assert.AreEqual(0, Integer(Length(OfKind(Run, TDcuFindingKind.Stale))), 'eine Sekunde ist keine Abweichung');
end;

procedure TDcuCheckTests.DcuInOutputFolderIsNeverStale;
begin
  Put(cOut, 'Foo.dcu', cOld, nil);
  Put(cLibA, 'Foo.pas', cNew, nil);
  Assert.AreEqual(0, Integer(Length(OfKind(Run, TDcuFindingKind.Stale))));
end;

procedure TDcuCheckTests.SourceInTheFolderOfTheDcuIsPreferred;
begin
  Put(cLibA, 'Foo.pas', cOld, nil);
  Put(cLibB, 'Foo.pas', cNew, nil);
  Put(cLibB, 'Foo.dcu', cOld + 0.5, nil);
  Assert.AreEqual(1, Integer(Length(OfKind(Run, TDcuFindingKind.Stale))), 'die .pas im selben Ordner ist jünger');
  Put(cLibA, 'Foo.dcu', cOld + 0.5, nil);
  Assert.AreEqual(1, Integer(Length(OfKind(Run, TDcuFindingKind.Stale))), 'die .dcu neben der älteren .pas nicht');
end;

procedure TDcuCheckTests.DifferentHeaderIsForeignVersion;
var
  mFound: TArray<TDcuFinding>;
  mResult: TDcuCheckResult;
begin
  Put(cRtl, 'A.dcu', cOld, Head('NEW1'));
  Put(cRtl, 'B.dcu', cOld, Head('NEW1'));
  Put(cRtl, 'C.dcu', cOld, Head('NEW1'));
  Put(cLibA, 'Foo.dcu', cOld, Head('OLD0'));
  Put(cLibA, 'Fine.dcu', cOld, Head('NEW1'));
  mResult := Run;
  Assert.IsTrue(mResult.ForeignChecked);
  mFound := OfKind(mResult, TDcuFindingKind.ForeignVersion);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Foo', mFound[0].UnitName);
  Assert.AreEqual('4F4C4430', mFound[0].Header);
  Assert.AreEqual('4E455731', mFound[0].Reference);
  Assert.IsTrue(mFound[0].Files[0].Removable);
end;

procedure TDcuCheckTests.ForeignInOutputFolderIsRemovable;
var
  mFound: TArray<TDcuFinding>;
begin
  Put(cRtl, 'A.dcu', cOld, Head('NEW1'));
  Put(cRtl, 'B.dcu', cOld, Head('NEW1'));
  Put(cRtl, 'C.dcu', cOld, Head('NEW1'));
  Put(cOut, 'Mine.dcu', cOld, Head('OLD0'));
  mFound := OfKind(Run, TDcuFindingKind.ForeignVersion);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.IsTrue(mFound[0].Files[0].Removable, 'der Neubau erzeugt sie neu');
end;

procedure TDcuCheckTests.TooFewReferenceFilesSkipTheHeaderCheck;
var
  mResult: TDcuCheckResult;
begin
  Put(cRtl, 'A.dcu', cOld, Head('NEW1'));
  Put(cRtl, 'B.dcu', cOld, Head('NEW1'));
  Put(cLibA, 'Foo.dcu', cOld, Head('OLD0'));
  mResult := Run;
  Assert.IsFalse(mResult.ForeignChecked);
  Assert.AreEqual(0, Integer(Length(OfKind(mResult, TDcuFindingKind.ForeignVersion))));
end;

procedure TDcuCheckTests.InconsistentReferenceSkipsTheHeaderCheck;
var
  mResult: TDcuCheckResult;
begin
  Put(cRtl, 'A.dcu', cOld, Head('NEW1'));
  Put(cRtl, 'B.dcu', cOld, Head('NEW2'));
  Put(cRtl, 'C.dcu', cOld, Head('NEW1'));
  Put(cLibA, 'Foo.dcu', cOld, Head('OLD0'));
  mResult := Run;
  Assert.IsFalse(mResult.ForeignChecked, 'der Kopf ist als Kennung nicht verlässlich');
  Assert.AreEqual(0, Integer(Length(mResult.Findings)));
end;

procedure TDcuCheckTests.UnreadableHeaderIsNotForeign;
begin
  Put(cRtl, 'A.dcu', cOld, Head('NEW1'));
  Put(cRtl, 'B.dcu', cOld, Head('NEW1'));
  Put(cRtl, 'C.dcu', cOld, Head('NEW1'));
  Put(cLibA, 'Foo.dcu', cOld, nil);
  Assert.AreEqual(0, Integer(Length(Run.Findings)));
end;

procedure TDcuCheckTests.UnitsFilterRestrictsTheCheck;
begin
  Put(cLibA, 'Foo.dcu', cOld, nil);
  Put(cLibB, 'Foo.dcu', cNew, nil);
  Put(cLibA, 'Bar.dcu', cOld, nil);
  Put(cLibB, 'Bar.dcu', cNew, nil);
  FInput.Units := ['foo'];
  Assert.AreEqual(1, Integer(Length(Run.Findings)));
  Assert.AreEqual('Foo', Run.Findings[0].UnitName);
end;

procedure TDcuCheckTests.RepeatedFolderIsScannedOnce;
var
  mResult: TDcuCheckResult;
begin
  Put(cLibA, 'Foo.dcu', cOld, nil);
  FInput.SearchFolders := [cLibA, LowerCase(cLibA), cLibA + '\'];
  mResult := Run;
  Assert.AreEqual(0, Integer(Length(mResult.Findings)), 'dieselbe Datei ist kein Duplikat');
  Assert.AreEqual(3, mResult.Folders, 'Ausgabeordner, ein Suchordner und der Bibliotheksordner');
end;

procedure TDcuCheckTests.FindingsAreOrderedByUnitAndKind;
var
  mResult: TDcuCheckResult;
begin
  Put(cLibA, 'Zed.dcu', cOld, nil);
  Put(cLibB, 'Zed.dcu', cNew, nil);
  Put(cLibA, 'Alpha.dcu', cOld, nil);
  Put(cLibA, 'Alpha.pas', cNew, nil);
  Put(cLibB, 'Alpha.dcu', cNew, nil);
  mResult := Run;
  Assert.AreEqual(3, Integer(Length(mResult.Findings)));
  Assert.AreEqual('Alpha', mResult.Findings[0].UnitName);
  Assert.AreEqual(Ord(TDcuFindingKind.Duplicate), Ord(mResult.Findings[0].Kind));
  Assert.AreEqual(Ord(TDcuFindingKind.Stale), Ord(mResult.Findings[1].Kind));
  Assert.AreEqual('Zed', mResult.Findings[2].UnitName);
end;

procedure TDcuCheckTests.IsUnderTakesWholeFolderNamesAndBothSeparators;
begin
  Assert.IsTrue(TDcuCheck.IsUnder('C:\Delphi\37.0', 'C:\Delphi\37.0'));
  Assert.IsTrue(TDcuCheck.IsUnder('C:\Delphi\37.0\', 'c:/delphi/37.0/lib/win32'));
  Assert.IsFalse(TDcuCheck.IsUnder('C:\Delphi\37.0', 'C:\Delphi\37.01\lib'), 'ganze Ordnernamen');
  Assert.IsFalse(TDcuCheck.IsUnder('', 'C:\Delphi'), 'ohne Installationsordner');
  Assert.IsFalse(TDcuCheck.IsUnder('C:\Delphi', ''));
end;

initialization
  TDUnitX.RegisterTestFixture(TDcuCheckTests);

end.
