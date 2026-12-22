/// <summary>Cache-Datei des leichten Namensindex der Bibliothek (#4020): schlankes Textformat nur mit Namen, je
/// Delphi-Version gemeinsam für alle Projekte.</summary>
/// <remarks>
/// Cache des Namensindex der Bibliothek (#4020) unter &lt;Wurzel&gt;\Index\&lt;IDE-Version&gt;\Bibliothek\
/// namen-&lt;Format&gt;.atlasnames, neben den Bibliotheks-Caches des vollen Index, aber mit eigener Endung: Aufräumen
/// und Verwaist-Prüfung der Index-Caches (*.atlasidx, projekt.txt) erfassen ihn nicht.
/// Format: Zeilen mit Tabulator getrennt, LF als Zeilenende.
/// - Kopf: atlas-library-names, Formatversion.
/// - U: Unit-Name, Datei, Änderungszeit in Millisekunden, Größe.
/// - N (zur letzten U-Zeile): Art (Ordnungszahl von TIndexSymbolKind), Zeile, Name, Signatur.
/// Namen und Signaturen enthalten weder Tabulator noch Zeilenumbruch (Bezeichner bzw. zusammengezogener Kopf).
/// Ein anderes Format oder eine kaputte Zeile gilt als kein Cache; dann wird neu gelesen.</remarks>
unit Atlas.Common.Index.LibraryNameCache;

interface

uses
  Atlas.Common.Index.Contract;

type
  TLibraryNameCache = record
  public const
    /// <summary>Formatversion; höher bei jeder Änderung an Format oder Lesen der Namen.</summary>
    cFormat = 1;
    cHeader = 'atlas-library-names';
  public
    /// <summary>Text der Cache-Datei zu AUnits.</summary>
    class function Write(const AUnits: TArray<TLibraryNameUnit>): string; static;
    /// <summary>Units aus dem Text einer Cache-Datei; False (AUnits leer) bei anderem Format oder kaputter Zeile.
    /// </summary>
    class function Read(const AText: string; out AUnits: TArray<TLibraryNameUnit>): Boolean; static;
    /// <summary>Gleiche Änderungszeit auf die Millisekunde (so genau steht sie in der Datei).</summary>
    class function SameStamp(const A, B: TDateTime): Boolean; static;
    /// <summary>Cache-Datei unter ARoot für AIdeVersion (BDS-Version wie "37.0"; '' = ohne Installation).</summary>
    class function FileFor(const ARoot, AIdeVersion: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Common.Index.CacheDirectory;

const
  cUnitLine = 'U';
  cNameLine = 'N';

/// <summary>Änderungszeit in ganzen Millisekunden.</summary>
function StampMs(const AStamp: TDateTime): Int64;
begin
  Result := Round(AStamp * MSecsPerDay);
end;

type
  /// <summary>Liest die Zeilen einer Cache-Datei.</summary>
  TCacheReader = record
    Units: TList<TLibraryNameUnit>;
    Names: TList<TLibraryName>;
    Current: TLibraryNameUnit;
    HasUnit: Boolean;
    /// <summary>Schließt die laufende Unit ab.</summary>
    procedure FlushUnit;
    /// <summary>U-Zeile; False, wenn sie kaputt ist.</summary>
    function TakeUnit(const AFields: TArray<string>): Boolean;
    /// <summary>N-Zeile; False, wenn sie kaputt ist oder keine Unit davor steht.</summary>
    function TakeName(const AFields: TArray<string>): Boolean;
    /// <summary>Eine Zeile; False, wenn sie kaputt ist.</summary>
    function TakeLine(const ALine: string): Boolean;
  end;

{ TCacheReader }

procedure TCacheReader.FlushUnit;
begin
  if HasUnit then
  begin
    Current.Names := Names.ToArray;
    Units.Add(Current);
    Names.Clear;
  end;
  HasUnit := False;
end;

function TCacheReader.TakeUnit(const AFields: TArray<string>): Boolean;
var
  mMs: Int64;
begin
  FlushUnit;
  Current := Default(TLibraryNameUnit);
  Result := (Length(AFields) = 5) and TryStrToInt64(AFields[3], mMs) and TryStrToInt64(AFields[4], Current.Size);
  if Result then
  begin
    Current.UnitName := AFields[1];
    Current.FileName := AFields[2];
    Current.Stamp := mMs / MSecsPerDay;
    HasUnit := True;
  end;
end;

function TCacheReader.TakeName(const AFields: TArray<string>): Boolean;
var
  mName: TLibraryName;
  mKind: Integer;
begin
  // Eine leere Signatur am Zeilenende kann beim Zerlegen fehlen.
  Result := HasUnit and (Length(AFields) in [4, 5]) and TryStrToInt(AFields[1], mKind) and
    (mKind >= Ord(Low(TIndexSymbolKind))) and (mKind <= Ord(High(TIndexSymbolKind))) and
    TryStrToInt(AFields[2], mName.Line) and (AFields[3] <> '');
  if Result then
  begin
    mName.Kind := TIndexSymbolKind(mKind);
    mName.Name := AFields[3];
    mName.Signature := '';
    if Length(AFields) = 5 then
    begin
      mName.Signature := AFields[4];
    end;
    Names.Add(mName);
  end;
end;

function TCacheReader.TakeLine(const ALine: string): Boolean;
var
  mFields: TArray<string>;
begin
  if ALine = '' then
  begin
    Exit(True);
  end;
  mFields := ALine.Split([#9]);
  if mFields[0] = cUnitLine then
  begin
    Result := TakeUnit(mFields);
  end
  else
  begin
    Result := (mFields[0] = cNameLine) and TakeName(mFields);
  end;
end;

{ TLibraryNameCache }

class function TLibraryNameCache.Write(const AUnits: TArray<TLibraryNameUnit>): string;
var
  mBuilder: TStringBuilder;
  mUnit: TLibraryNameUnit;
  mName: TLibraryName;
begin
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append(cHeader).Append(#9).Append(IntToStr(cFormat)).Append(#10);
    for mUnit in AUnits do
    begin
      mBuilder.Append(cUnitLine).Append(#9).Append(mUnit.UnitName).Append(#9).Append(mUnit.FileName).Append(#9)
        .Append(IntToStr(StampMs(mUnit.Stamp))).Append(#9).Append(IntToStr(mUnit.Size)).Append(#10);
      for mName in mUnit.Names do
      begin
        mBuilder.Append(cNameLine).Append(#9).Append(IntToStr(Ord(mName.Kind))).Append(#9)
          .Append(IntToStr(mName.Line)).Append(#9).Append(mName.Name).Append(#9).Append(mName.Signature).Append(#10);
      end;
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TLibraryNameCache.Read(const AText: string; out AUnits: TArray<TLibraryNameUnit>): Boolean;
var
  mReader: TCacheReader;
  mLines: TArray<string>;
  mPos: Integer;
begin
  AUnits := nil;
  // Eine Byte-Order-Markierung vorn (Datei als UTF-8 geschrieben, ohne Erkennung gelesen) zählt nicht.
  if AText.StartsWith(#$FEFF) then
  begin
    mLines := Copy(AText, 2, MaxInt).Split([#10]);
  end
  else
  begin
    mLines := AText.Split([#10]);
  end;
  if (Length(mLines) = 0) or (mLines[0] <> cHeader + #9 + IntToStr(cFormat)) then
  begin
    Exit(False);
  end;
  mReader := Default(TCacheReader);
  mReader.Units := TList<TLibraryNameUnit>.Create;
  mReader.Names := TList<TLibraryName>.Create;
  try
    for mPos := 1 to High(mLines) do
    begin
      if not mReader.TakeLine(mLines[mPos]) then
      begin
        Exit(False);
      end;
    end;
    mReader.FlushUnit;
    AUnits := mReader.Units.ToArray;
    Result := True;
  finally
    mReader.Names.Free;
    mReader.Units.Free;
  end;
end;

class function TLibraryNameCache.SameStamp(const A, B: TDateTime): Boolean;
begin
  Result := StampMs(A) = StampMs(B);
end;

class function TLibraryNameCache.FileFor(const ARoot, AIdeVersion: string): string;
begin
  Result := TPath.Combine(TPath.Combine(TIndexCacheDirectory.VersionFolder(ARoot, AIdeVersion),
    TIndexCacheDirectory.cLibraryFolder), 'namen-' + IntToStr(cFormat) + '.atlasnames');
end;

end.
