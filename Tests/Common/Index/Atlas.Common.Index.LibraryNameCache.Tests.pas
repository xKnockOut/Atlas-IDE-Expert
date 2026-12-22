unit Atlas.Common.Index.LibraryNameCache.Tests;

// Tests für die Cache-Datei des Namensindex der Bibliothek (#4020): Units mit Stand und Namen kommen unverändert
// zurück; fremdes Format, kaputte Zeilen und leerer Text gelten als kein Cache; Ablage je Delphi-Version.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TLibraryNameCacheTests = class
  private
    /// <summary>Zwei Units, die zweite mit Routine (Signatur) und Konstante.</summary>
    function SampleUnits: TArray<TLibraryNameUnit>;
  public
    [Test]
    procedure RoundTripKeepsUnitsAndNames;
    [Test]
    procedure OtherFormatIsNoCache;
    [Test]
    procedure BrokenLineIsNoCache;
    [Test]
    procedure EmptyTextIsNoCache;
    [Test]
    procedure ByteOrderMarkIsIgnored;
    [Test]
    procedure FileLiesInLibraryFolderOfVersion;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.LibraryNameCache;

/// <summary>Name mit Art, Zeile und Signatur.</summary>
function NameOf(const AName: string; AKind: TIndexSymbolKind; ALine: Integer;
  const ASignature: string): TLibraryName;
begin
  Result.Name := AName;
  Result.Kind := AKind;
  Result.Line := ALine;
  Result.Signature := ASignature;
end;

{ TLibraryNameCacheTests }

function TLibraryNameCacheTests.SampleUnits: TArray<TLibraryNameUnit>;
begin
  SetLength(Result, 2);
  Result[0].UnitName := 'Leer';
  Result[0].FileName := 'C:\Lib\Leer.pas';
  Result[0].Stamp := EncodeDate(2026, 1, 2) + EncodeTime(3, 4, 5, 678);
  Result[0].Size := 12;
  Result[1].UnitName := 'Winapi.ShellAPI';
  Result[1].FileName := 'C:\Program Files\Embarcadero\source\rtl\win\Winapi.ShellAPI.pas';
  Result[1].Stamp := EncodeDate(2025, 5, 6);
  Result[1].Size := 5000000000;
  Result[1].Names := [NameOf('ShellExecute', TIndexSymbolKind.Routine, 41,
    'function ShellExecute(hWnd: HWND; Operation: LPCWSTR): HINST; stdcall;'),
    NameOf('SE_ERR_FNF', TIndexSymbolKind.Constant, 7, '')];
end;

procedure TLibraryNameCacheTests.RoundTripKeepsUnitsAndNames;
var
  mUnits: TArray<TLibraryNameUnit>;
begin
  Assert.IsTrue(TLibraryNameCache.Read(TLibraryNameCache.Write(SampleUnits), mUnits));
  Assert.AreEqual(2, Integer(Length(mUnits)));
  Assert.AreEqual('Leer', mUnits[0].UnitName);
  Assert.AreEqual(0, Integer(Length(mUnits[0].Names)));
  Assert.IsTrue(TLibraryNameCache.SameStamp(SampleUnits[0].Stamp, mUnits[0].Stamp));
  Assert.AreEqual('C:\Program Files\Embarcadero\source\rtl\win\Winapi.ShellAPI.pas', mUnits[1].FileName);
  Assert.IsTrue(mUnits[1].Size = 5000000000);
  Assert.AreEqual(2, Integer(Length(mUnits[1].Names)));
  Assert.AreEqual('ShellExecute', mUnits[1].Names[0].Name);
  Assert.AreEqual(Ord(TIndexSymbolKind.Routine), Ord(mUnits[1].Names[0].Kind));
  Assert.AreEqual(41, mUnits[1].Names[0].Line);
  Assert.AreEqual('function ShellExecute(hWnd: HWND; Operation: LPCWSTR): HINST; stdcall;',
    mUnits[1].Names[0].Signature);
  Assert.AreEqual(Ord(TIndexSymbolKind.Constant), Ord(mUnits[1].Names[1].Kind));
end;

procedure TLibraryNameCacheTests.OtherFormatIsNoCache;
var
  mUnits: TArray<TLibraryNameUnit>;
begin
  Assert.IsFalse(TLibraryNameCache.Read(StringReplace(TLibraryNameCache.Write(SampleUnits),
    #9 + IntToStr(TLibraryNameCache.cFormat) + #10, #9'0'#10, []), mUnits));
  Assert.AreEqual(0, Integer(Length(mUnits)));
end;

procedure TLibraryNameCacheTests.BrokenLineIsNoCache;
var
  mUnits: TArray<TLibraryNameUnit>;
begin
  Assert.IsFalse(TLibraryNameCache.Read(TLibraryNameCache.Write(SampleUnits) + 'N'#9'x'#10, mUnits));
  Assert.IsFalse(TLibraryNameCache.Read(TLibraryNameCache.Write(nil) + 'N'#9'3'#9'1'#9'A'#9#10, mUnits));
end;

procedure TLibraryNameCacheTests.EmptyTextIsNoCache;
var
  mUnits: TArray<TLibraryNameUnit>;
begin
  Assert.IsFalse(TLibraryNameCache.Read('', mUnits));
  Assert.IsTrue(TLibraryNameCache.Read(TLibraryNameCache.Write(nil), mUnits));
  Assert.AreEqual(0, Integer(Length(mUnits)));
end;

procedure TLibraryNameCacheTests.ByteOrderMarkIsIgnored;
var
  mUnits: TArray<TLibraryNameUnit>;
begin
  // Mit UTF-8 geschrieben und ohne Erkennung der Kodierung gelesen, steht die Markierung noch vorn.
  Assert.IsTrue(TLibraryNameCache.Read(#$FEFF + TLibraryNameCache.Write(SampleUnits), mUnits));
  Assert.AreEqual(2, Integer(Length(mUnits)));
end;

procedure TLibraryNameCacheTests.FileLiesInLibraryFolderOfVersion;
var
  mFile: string;
begin
  mFile := TLibraryNameCache.FileFor('Wurzel', '37.0');
  Assert.AreEqual('namen-' + IntToStr(TLibraryNameCache.cFormat) + '.atlasnames', ExtractFileName(mFile));
  Assert.IsTrue(Pos('37.0', mFile) > 0, mFile);
  Assert.IsTrue(Pos('Bibliothek', mFile) > 0, mFile);
end;

end.
