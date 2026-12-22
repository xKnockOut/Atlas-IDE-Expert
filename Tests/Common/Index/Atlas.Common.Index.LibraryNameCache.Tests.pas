/// <summary>Tests für die Cache-Datei des Namensindex der Bibliothek (#4020): Units mit Stand und Namen kommen
/// unverändert zurück; fremdes Format, kaputte Zeilen und leerer Text gelten als kein Cache; Ablage je
/// Delphi-Version.</summary>
unit Atlas.Common.Index.LibraryNameCache.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  /// <summary>Schreiben und Lesen der Cache-Datei.</summary>
  [TestFixture]
  TLibraryNameCacheTests = class
  private
    /// <summary>Zwei Units, die zweite mit Routine (Signatur) und Konstante.</summary>
    function SampleUnits: TArray<TLibraryNameUnit>;
  public
    /// <summary>Units mit Stand, Namen, Zeilen und Signaturen kommen unverändert zurück.</summary>
    [Test]
    procedure RoundTripKeepsUnitsAndNames;
    /// <summary>Helfer mit Zieltyp und Mitgliedern kommen unverändert zurück.</summary>
    [Test]
    procedure RoundTripKeepsHelpers;
    /// <summary>Eine Datei mit anderer Formatnummer gilt nicht.</summary>
    [Test]
    procedure OtherFormatIsNoCache;
    /// <summary>Eine unlesbare Zeile verwirft die ganze Datei.</summary>
    [Test]
    procedure BrokenLineIsNoCache;
    /// <summary>Leerer Text ist kein Cache.</summary>
    [Test]
    procedure EmptyTextIsNoCache;
    /// <summary>Eine Byte-Order-Markierung am Anfang stört nicht.</summary>
    [Test]
    procedure ByteOrderMarkIsIgnored;
    /// <summary>Die Datei liegt im Bibliotheksordner der Delphi-Version.</summary>
    [Test]
    procedure FileLiesInLibraryFolderOfVersion;
    /// <summary>Die Kopfzeile nennt die Zahl der Units und Namen, ohne dass die Datei ganz gelesen wird.</summary>
    [Test]
    procedure HeaderCountsUnitsAndNames;
    /// <summary>Andere Plattform, andere bedingte Zweige: je Plattform eine Cache-Datei.</summary>
    [Test]
    procedure FilePerPlatform;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Preprocessor,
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
  SetLength(Result[1].Helpers, 2);
  Result[1].Helpers[0].Name := 'THandleHelper';
  Result[1].Helpers[0].Target := 'Winapi.Windows.THandle';
  Result[1].Helpers[0].Members := [NameOf('Valid', TIndexSymbolKind.Method, 90, 'function Valid: Boolean;'),
    NameOf('cNone', TIndexSymbolKind.Constant, 91, '')];
  Result[1].Helpers[1].Name := 'TLeerHelper';
  Result[1].Helpers[1].Target := 'string';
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
  Assert.AreEqual<Int64>(5000000000, mUnits[1].Size);
  Assert.AreEqual(2, Integer(Length(mUnits[1].Names)));
  Assert.AreEqual('ShellExecute', mUnits[1].Names[0].Name);
  Assert.AreEqual(Ord(TIndexSymbolKind.Routine), Ord(mUnits[1].Names[0].Kind));
  Assert.AreEqual(41, mUnits[1].Names[0].Line);
  Assert.AreEqual('function ShellExecute(hWnd: HWND; Operation: LPCWSTR): HINST; stdcall;',
    mUnits[1].Names[0].Signature);
  Assert.AreEqual(Ord(TIndexSymbolKind.Constant), Ord(mUnits[1].Names[1].Kind));
end;

procedure TLibraryNameCacheTests.RoundTripKeepsHelpers;
var
  mUnits: TArray<TLibraryNameUnit>;
begin
  Assert.IsTrue(TLibraryNameCache.Read(TLibraryNameCache.Write(SampleUnits), mUnits));
  Assert.AreEqual(0, Integer(Length(mUnits[0].Helpers)));
  Assert.AreEqual(2, Integer(Length(mUnits[1].Helpers)));
  Assert.AreEqual('THandleHelper', mUnits[1].Helpers[0].Name);
  Assert.AreEqual('Winapi.Windows.THandle', mUnits[1].Helpers[0].Target);
  Assert.AreEqual(2, Integer(Length(mUnits[1].Helpers[0].Members)));
  Assert.AreEqual('function Valid: Boolean;', mUnits[1].Helpers[0].Members[0].Signature);
  Assert.AreEqual('cNone', mUnits[1].Helpers[0].Members[1].Name);
  Assert.AreEqual('string', mUnits[1].Helpers[1].Target);
  Assert.AreEqual(0, Integer(Length(mUnits[1].Helpers[1].Members)));
end;

procedure TLibraryNameCacheTests.OtherFormatIsNoCache;
var
  mUnits: TArray<TLibraryNameUnit>;
begin
  Assert.IsFalse(TLibraryNameCache.Read(StringReplace(TLibraryNameCache.Write(SampleUnits),
    #9 + IntToStr(TLibraryNameCache.cFormat) + #9, #9'0'#9, []), mUnits));
  Assert.AreEqual(0, Integer(Length(mUnits)));
end;

procedure TLibraryNameCacheTests.BrokenLineIsNoCache;
var
  mUnits: TArray<TLibraryNameUnit>;
begin
  Assert.IsFalse(TLibraryNameCache.Read(TLibraryNameCache.Write(SampleUnits) + 'N'#9'x'#10, mUnits));
  Assert.IsFalse(TLibraryNameCache.Read(TLibraryNameCache.Write(nil) + 'N'#9'3'#9'1'#9'A'#9#10, mUnits));
  Assert.IsFalse(TLibraryNameCache.Read(TLibraryNameCache.Write(nil) + 'H'#9'A'#9'B'#10, mUnits), 'Helfer ohne Unit');
  Assert.IsFalse(TLibraryNameCache.Read(TLibraryNameCache.Write(Copy(SampleUnits, 0, 1)) + 'M'#9'3'#9'1'#9'A'#9#10,
    mUnits), 'Mitglied ohne Helfer');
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
  mFile := TLibraryNameCache.FileFor('Wurzel', '37.0', TPascalPreprocessor.PredefinedSymbols('Win64', 37.0));
  Assert.StartsWith('namen-' + IntToStr(TLibraryNameCache.cFormat) + '-Win64-', ExtractFileName(mFile));
  Assert.EndsWith('.atlasnames', mFile);
  Assert.IsTrue(Pos('37.0', mFile) > 0, mFile);
  Assert.IsTrue(Pos('Bibliothek', mFile) > 0, mFile);
end;

procedure TLibraryNameCacheTests.HeaderCountsUnitsAndNames;
var
  mUnits, mNames: Integer;
begin
  Assert.IsTrue(TLibraryNameCache.ReadCounts(TLibraryNameCache.Write(SampleUnits).Split([#10])[0], mUnits, mNames));
  Assert.AreEqual(2, mUnits);
  Assert.AreEqual(2, mNames);
  Assert.IsFalse(TLibraryNameCache.ReadCounts('atlas-library-names'#9'0'#9'2'#9'2', mUnits, mNames), 'anderes Format');
  Assert.IsFalse(TLibraryNameCache.ReadCounts('', mUnits, mNames));
end;

procedure TLibraryNameCacheTests.FilePerPlatform;
begin
  Assert.AreNotEqual(TLibraryNameCache.FileFor('W', '37.0', TPascalPreprocessor.PredefinedSymbols('Win32', 37.0)),
    TLibraryNameCache.FileFor('W', '37.0', TPascalPreprocessor.PredefinedSymbols('Win64', 37.0)));
  // Dieselbe Plattform für den Compiler, aber andere Symbole und damit andere Zweige.
  Assert.AreNotEqual(TLibraryNameCache.FileFor('W', '37.0', TPascalPreprocessor.PredefinedSymbols('Win64', 37.0)),
    TLibraryNameCache.FileFor('W', '37.0', TPascalPreprocessor.PredefinedSymbols('Win64x', 37.0)), 'Win64x');
end;

end.
