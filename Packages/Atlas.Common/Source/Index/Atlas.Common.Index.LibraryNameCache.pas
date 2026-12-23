/// <summary>Cache-Datei des leichten Namensindex der Bibliothek (#4020): schlankes Textformat nur mit Namen, je
/// Delphi-Version und Plattform gemeinsam für alle Projekte.</summary>
/// <remarks>
/// Cache des Namensindex der Bibliothek (#4020) unter &lt;Wurzel&gt;\Index\&lt;IDE-Version&gt;\Bibliothek\
/// namen-&lt;Format&gt;-&lt;Plattform&gt;-&lt;Hash der Symbole&gt;.atlasnames (die Symbole bestimmen die bedingten
/// Zweige; Win64 und Win64x sind dieselbe Plattform mit anderen), neben den
/// Bibliotheks-Caches des vollen Index, aber mit eigener Endung: Aufräumen
/// und Verwaist-Prüfung der Index-Caches (*.atlasidx, projekt.txt) erfassen ihn nicht; „Index löschen“ nimmt ihn mit.
/// Format: Zeilen mit Tabulator getrennt, LF als Zeilenende.
/// - Kopf: atlas-library-names, Formatversion, Zahl der Units, Zahl der Namen.
/// - U: Unit-Name, Datei, Änderungszeit in Millisekunden, Größe.
/// - N (zur letzten U-Zeile): Art (Ordnungszahl von TIndexSymbolKind), Zeile, Name, Signatur.
/// - H (zur letzten U-Zeile): Name und Zieltyp eines Helfers.
/// - M (zur letzten H-Zeile): sein Mitglied, Felder wie bei N.
/// Namen und Signaturen enthalten weder Tabulator noch Zeilenumbruch (Bezeichner bzw. zusammengezogener Kopf).
/// Ein anderes Format oder eine kaputte Zeile gilt als kein Cache; dann wird neu gelesen.</remarks>
unit Atlas.Common.Index.LibraryNameCache;

interface

uses
  Atlas.Common.Index.Contract;

type
  /// <summary>Schreibt und liest die Cache-Datei als Text.</summary>
  TLibraryNameCache = record
  public const
    /// <summary>Formatversion; höher bei jeder Änderung an Format oder Lesen der Namen.</summary>
    cFormat = 3;
    cHeader = 'atlas-library-names';
  public
    /// <summary>Text der Cache-Datei zu AUnits.</summary>
    class function Write(const AUnits: TArray<TLibraryNameUnit>): string; static;
    /// <summary>Units aus dem Text einer Cache-Datei; False (AUnits leer) bei anderem Format oder kaputter Zeile.
    /// </summary>
    class function Read(const AText: string; out AUnits: TArray<TLibraryNameUnit>): Boolean; static;
    /// <summary>Zahl der Units und Namen aus der Kopfzeile ALine (ohne Zeilenende); False bei anderem Format.</summary>
    class function ReadCounts(const ALine: string; out AUnits, ANames: Integer): Boolean; static;
    /// <summary>Gleiche Änderungszeit auf die Millisekunde (so genau steht sie in der Datei).</summary>
    class function SameStamp(const A, B: TDateTime): Boolean; static;
    /// <summary>Cache-Datei unter ARoot für AIdeVersion (BDS-Version wie "37.0"; '' = ohne Installation) und die
    /// Symbole ADefines.</summary>
    class function FileFor(const ARoot, AIdeVersion: string; const ADefines: TArray<string>): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.Pascal.Preprocessor;

const
  cUnitLine = 'U';
  cNameLine = 'N';
  cHelperLine = 'H';
  cMemberLine = 'M';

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
    Helpers: TList<TLibraryHelper>;
    Members: TList<TLibraryName>;
    Current: TLibraryNameUnit;
    HasUnit: Boolean;
    Helper: TLibraryHelper;
    HasHelper: Boolean;
    /// <summary>Schließt den laufenden Helfer ab.</summary>
    procedure FlushHelper;
    /// <summary>Schließt die laufende Unit ab.</summary>
    procedure FlushUnit;
    /// <summary>U-Zeile; False, wenn sie kaputt ist.</summary>
    function TakeUnit(const AFields: TArray<string>): Boolean;
    /// <summary>N- oder M-Zeile nach ANames; False, wenn sie kaputt ist.</summary>
    function TakeName(const AFields: TArray<string>; ANames: TList<TLibraryName>): Boolean;
    /// <summary>H-Zeile; False, wenn sie kaputt ist.</summary>
    function TakeHelper(const AFields: TArray<string>): Boolean;
    /// <summary>Eine Zeile; False, wenn sie kaputt ist.</summary>
    function TakeLine(const ALine: string): Boolean;
  end;

{ TCacheReader }

procedure TCacheReader.FlushHelper;
begin
  if HasHelper then
  begin
    Helper.Members := Members.ToArray;
    Helpers.Add(Helper);
    Members.Clear;
  end;
  HasHelper := False;
end;

procedure TCacheReader.FlushUnit;
begin
  FlushHelper;
  if HasUnit then
  begin
    Current.Names := Names.ToArray;
    Current.Helpers := Helpers.ToArray;
    Units.Add(Current);
    Names.Clear;
    Helpers.Clear;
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

function TCacheReader.TakeHelper(const AFields: TArray<string>): Boolean;
begin
  FlushHelper;
  Helper := Default(TLibraryHelper);
  Result := (Length(AFields) = 3) and (AFields[1] <> '') and (AFields[2] <> '');
  if Result then
  begin
    Helper.Name := AFields[1];
    Helper.Target := AFields[2];
    HasHelper := True;
  end;
end;

function TCacheReader.TakeName(const AFields: TArray<string>; ANames: TList<TLibraryName>): Boolean;
var
  mName: TLibraryName;
  mKind: Integer;
begin
  // Eine leere Signatur am Zeilenende kann beim Zerlegen fehlen.
  Result := (Length(AFields) in [4, 5]) and TryStrToInt(AFields[1], mKind) and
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
    ANames.Add(mName);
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
  else if mFields[0] = cHelperLine then
  begin
    Result := HasUnit and TakeHelper(mFields);
  end
  else if mFields[0] = cMemberLine then
  begin
    Result := HasHelper and TakeName(mFields, Members);
  end
  else
  begin
    Result := (mFields[0] = cNameLine) and HasUnit and TakeName(mFields, Names);
  end;
end;

/// <summary>Zeilen der Art AKind (N oder M) zu ANames an ABuilder.</summary>
procedure AppendNames(ABuilder: TStringBuilder; const AKind: string; const ANames: TArray<TLibraryName>);
var
  mName: TLibraryName;
begin
  for mName in ANames do
  begin
    ABuilder.Append(AKind).Append(#9).Append(IntToStr(Ord(mName.Kind))).Append(#9)
      .Append(IntToStr(mName.Line)).Append(#9).Append(mName.Name).Append(#9).Append(mName.Signature).Append(#10);
  end;
end;

{ TLibraryNameCache }

class function TLibraryNameCache.Write(const AUnits: TArray<TLibraryNameUnit>): string;
var
  mBuilder: TStringBuilder;
  mUnit: TLibraryNameUnit;
  mHelper: TLibraryHelper;
  mNames: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    mNames := 0;
    for mUnit in AUnits do
    begin
      Inc(mNames, Length(mUnit.Names));
    end;
    mBuilder.Append(cHeader).Append(#9).Append(IntToStr(cFormat)).Append(#9).Append(IntToStr(Length(AUnits)))
      .Append(#9).Append(IntToStr(mNames)).Append(#10);
    for mUnit in AUnits do
    begin
      mBuilder.Append(cUnitLine).Append(#9).Append(mUnit.UnitName).Append(#9).Append(mUnit.FileName).Append(#9)
        .Append(IntToStr(StampMs(mUnit.Stamp))).Append(#9).Append(IntToStr(mUnit.Size)).Append(#10);
      AppendNames(mBuilder, cNameLine, mUnit.Names);
      for mHelper in mUnit.Helpers do
      begin
        mBuilder.Append(cHelperLine).Append(#9).Append(mHelper.Name).Append(#9).Append(mHelper.Target).Append(#10);
        AppendNames(mBuilder, cMemberLine, mHelper.Members);
      end;
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TLibraryNameCache.ReadCounts(const ALine: string; out AUnits, ANames: Integer): Boolean;
var
  mFields: TArray<string>;
begin
  AUnits := 0;
  ANames := 0;
  // Eine Byte-Order-Markierung vorn (Datei als UTF-8 geschrieben, ohne Erkennung gelesen) zählt nicht.
  mFields := ALine.TrimLeft([#$FEFF]).Split([#9]);
  Result := (Length(mFields) = 4) and (mFields[0] = cHeader) and (mFields[1] = IntToStr(cFormat)) and
    TryStrToInt(mFields[2], AUnits) and TryStrToInt(mFields[3], ANames);
end;

class function TLibraryNameCache.Read(const AText: string; out AUnits: TArray<TLibraryNameUnit>): Boolean;
var
  mReader: TCacheReader;
  mLines: TArray<string>;
  mPos, mUnits, mNames: Integer;
begin
  AUnits := nil;
  mLines := AText.Split([#10]);
  if (Length(mLines) = 0) or not ReadCounts(mLines[0], mUnits, mNames) then
  begin
    Exit(False);
  end;
  mReader := Default(TCacheReader);
  mReader.Units := TList<TLibraryNameUnit>.Create;
  mReader.Names := TList<TLibraryName>.Create;
  mReader.Helpers := TList<TLibraryHelper>.Create;
  mReader.Members := TList<TLibraryName>.Create;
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
    mReader.Members.Free;
    mReader.Helpers.Free;
    mReader.Names.Free;
    mReader.Units.Free;
  end;
end;

class function TLibraryNameCache.SameStamp(const A, B: TDateTime): Boolean;
begin
  Result := StampMs(A) = StampMs(B);
end;

class function TLibraryNameCache.FileFor(const ARoot, AIdeVersion: string; const ADefines: TArray<string>): string;
begin
  Result := TPath.Combine(TPath.Combine(TIndexCacheDirectory.VersionFolder(ARoot, AIdeVersion),
    TIndexCacheDirectory.cLibraryFolder), 'namen-' + IntToStr(cFormat) + '-' +
    TPascalPreprocessor.PlatformOf(ADefines) + '-' + TIndexCacheDirectory.KeyHash(String.Join(';', ADefines)) +
    '.atlasnames');
end;

end.
