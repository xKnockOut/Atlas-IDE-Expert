/// <summary>Unterstützte Delphi-Versionen eines Projekts aus versions.minimum (#574): liest die Angabe in allen
/// üblichen Schreibweisen.</summary>
/// <remarks>
/// Unterstützte Delphi-Versionen eines Projekts (versions.minimum, #574): Die Einstellung nennt die älteste Version
/// ("12", "10.4", "XE7", "Delphi 11", "2009"), wie bei delphiVersion auch als BDS-Version der Registry ("23.0" für
/// Delphi 12) oder als Compilerversion ab Delphi 13 ("37.0"); unterstützt ist alles ab ihr.
/// Samples liefert die Compilerversionen, gegen die ein Versionszweig auf „immer gleich“ geprüft wird: alle
/// bekannten Versionen ab der ältesten und dazu eine ferne künftige, damit {$IF CompilerVersion &lt; 40} nicht als
/// immer wahr gilt, nur weil Atlas noch keine neuere Version kennt.</remarks>
unit Atlas.Common.DelphiVersions.Supported;

interface

type
  TSupportedVersions = record
  public const
    /// <summary>Vorgabe von versions.minimum: Delphi 12 (Compilerversion 36.0).</summary>
    cDefaultMinimum = '12';
    /// <summary>Compilerversion der ältesten unterstützten Version, wenn die Einstellung leer ist.</summary>
    cDefaultCompilerVersion = 36.0;
    /// <summary>Stellvertreter für alle künftigen Versionen.</summary>
    cFuture = 99.0;
  public
    /// <summary>Compilerversion zur Einstellung AText (Produktname, BDS-Version der Registry oder Compilerversion);
    /// False, wenn sie keine bekannte Version nennt. Leer gilt als Vorgabe.</summary>
    class function TryParse(const AText: string; out ACompilerVersion: Double): Boolean; static;
    /// <summary>Compilerversion zur Einstellung; bei Unbekanntem die Vorgabe.</summary>
    class function CompilerVersionOf(const AText: string): Double; static;
    /// <summary>Compilerversionen ab AMinimum für die Prüfung eines Zweigs, aufsteigend, mit cFuture am Ende.</summary>
    class function Samples(AMinimum: Double): TArray<Double>; static;
    /// <summary>Name der Version zur Compilerversion ("Delphi 12"); sonst "CompilerVersion 38".</summary>
    class function DisplayName(ACompilerVersion: Double): string; static;
    /// <summary>Das Symbol VER… zur Compilerversion ("VER360").</summary>
    class function VersionSymbol(ACompilerVersion: Double): string; static;
    /// <summary>Ist ASymbol (Großschreibung) vom Compiler abhängig von der Version: VER…, UNICODE,
    /// CONDITIONALEXPRESSIONS? Ist es, steht in AValue, ob es in ACompilerVersion gesetzt ist.</summary>
    class function SymbolValue(const ASymbol: string; ACompilerVersion: Double; out AValue: Boolean): Boolean;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.Math;

type
  TKnownVersion = record
    CompilerVersion: Double;
    /// <summary>Namen der Einstellung, durch "|" getrennt; der erste ist der Anzeigename ohne "Delphi ".</summary>
    Names: string;
  end;

const
  cPrefix = 'DELPHI ';
  cVersionPrefix = 'VER';
  cNameSeparator = '|';
  cUnicodeSince = 20.0;
  cDelphi2006 = 18.0;
  cDelphi2007 = 18.5;
  cExpressionsSince = 14.0;
  cScale = 10;
  /// <summary>BDS-Versionen der Registry: bis 12 (XE5) liegt die Compilerversion 14 darüber, von 14 (XE6) bis 23
  /// (Delphi 12) 13, ab 24 (Delphi 13) sind beide gleich.</summary>
  cBdsLowest = 6.0;
  cBdsXe5 = 12.0;
  cBdsXe6 = 14.0;
  cBdsSynchronous = 24.0;
  cBdsGapOld = 14.0;
  cBdsGap = 13.0;
  cZeroSuffix = '.0';
  cUnicode = 'UNICODE';
  cConditionalExpressions = 'CONDITIONALEXPRESSIONS';
  cKnown: array[0..23] of TKnownVersion = (
    (CompilerVersion: 14.0; Names: '6'),
    (CompilerVersion: 15.0; Names: '7'),
    (CompilerVersion: 16.0; Names: '8'),
    (CompilerVersion: 17.0; Names: '2005'),
    (CompilerVersion: 18.0; Names: '2006'),
    (CompilerVersion: 18.5; Names: '2007'),
    (CompilerVersion: 20.0; Names: '2009'),
    (CompilerVersion: 21.0; Names: '2010'),
    (CompilerVersion: 22.0; Names: 'XE'),
    (CompilerVersion: 23.0; Names: 'XE2'),
    (CompilerVersion: 24.0; Names: 'XE3'),
    (CompilerVersion: 25.0; Names: 'XE4'),
    (CompilerVersion: 26.0; Names: 'XE5'),
    (CompilerVersion: 27.0; Names: 'XE6'),
    (CompilerVersion: 28.0; Names: 'XE7'),
    (CompilerVersion: 29.0; Names: 'XE8'),
    (CompilerVersion: 30.0; Names: '10|10 Seattle'),
    (CompilerVersion: 31.0; Names: '10.1|10.1 Berlin'),
    (CompilerVersion: 32.0; Names: '10.2|10.2 Tokyo'),
    (CompilerVersion: 33.0; Names: '10.3|10.3 Rio'),
    (CompilerVersion: 34.0; Names: '10.4|10.4 Sydney'),
    (CompilerVersion: 35.0; Names: '11|11 Alexandria'),
    (CompilerVersion: 36.0; Names: '12|12 Athens'),
    (CompilerVersion: 37.0; Names: '13|13 Florence'));

/// <summary>Zeile der Tabelle zu AName (ohne "Delphi ", Großschreibung); -1 ohne Treffer.</summary>
function IndexOfName(const AName: string): Integer;
var
  mIndex: Integer;
  mName: string;
begin
  for mIndex := 0 to High(cKnown) do
  begin
    for mName in cKnown[mIndex].Names.Split([cNameSeparator]) do
    begin
      if SameText(mName, AName) then
      begin
        Exit(mIndex);
      end;
    end;
  end;
  Result := -1;
end;

/// <summary>Name ohne Vorsatz "Delphi " und ohne überzählige Leerzeichen.</summary>
function PlainName(const AText: string): string;
begin
  Result := Trim(AText);
  if SameText(Copy(Result, 1, Length(cPrefix)), cPrefix) then
  begin
    Result := Trim(Copy(Result, Length(cPrefix) + 1, MaxInt));
  end;
end;

/// <summary>Compilerversion zur BDS-Version ABds der Registry (23.0 = Delphi 12 = 36.0); False außerhalb der
/// bekannten.</summary>
function BdsToCompiler(ABds: Double; out ACompilerVersion: Double): Boolean;
begin
  Result := True;
  if ABds >= cBdsSynchronous then
  begin
    ACompilerVersion := ABds;
  end
  else if ABds >= cBdsXe6 then
  begin
    ACompilerVersion := ABds + cBdsGap;
  end
  else if (ABds >= cBdsLowest) and (ABds <= cBdsXe5) then
  begin
    ACompilerVersion := ABds + cBdsGapOld;
  end
  else
  begin
    Result := False;
  end;
end;

{ TSupportedVersions }

class function TSupportedVersions.TryParse(const AText: string; out ACompilerVersion: Double): Boolean;
var
  mName: string;
  mIndex: Integer;
  mNumber: Double;
begin
  mName := PlainName(AText);
  ACompilerVersion := cDefaultCompilerVersion;
  if mName = '' then
  begin
    Exit(True);
  end;
  // "12" und "12.0" meinen Delphi 12, "10.4" Delphi 10.4.
  mIndex := IndexOfName(mName);
  if (mIndex < 0) and mName.EndsWith(cZeroSuffix) then
  begin
    mIndex := IndexOfName(Copy(mName, 1, Length(mName) - Length(cZeroSuffix)));
  end;
  if mIndex >= 0 then
  begin
    ACompilerVersion := cKnown[mIndex].CompilerVersion;
    Exit(True);
  end;
  // Sonst die BDS-Version der Registry ("23.0"); ab Delphi 13 ist sie die Compilerversion.
  Result := TryStrToFloat(mName, mNumber, TFormatSettings.Invariant) and BdsToCompiler(mNumber, ACompilerVersion);
  if not Result then
  begin
    ACompilerVersion := cDefaultCompilerVersion;
  end;
end;

class function TSupportedVersions.CompilerVersionOf(const AText: string): Double;
begin
  if not TryParse(AText, Result) then
  begin
    Result := cDefaultCompilerVersion;
  end;
end;

class function TSupportedVersions.Samples(AMinimum: Double): TArray<Double>;
var
  mKnown: TKnownVersion;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(cKnown) + 2);
  mCount := 0;
  Result[mCount] := AMinimum;
  Inc(mCount);
  for mKnown in cKnown do
  begin
    if mKnown.CompilerVersion > AMinimum then
    begin
      Result[mCount] := mKnown.CompilerVersion;
      Inc(mCount);
    end;
  end;
  if cFuture > Result[mCount - 1] then
  begin
    Result[mCount] := cFuture;
    Inc(mCount);
  end;
  SetLength(Result, mCount);
end;

class function TSupportedVersions.DisplayName(ACompilerVersion: Double): string;
var
  mKnown: TKnownVersion;
begin
  for mKnown in cKnown do
  begin
    if SameValue(mKnown.CompilerVersion, ACompilerVersion) then
    begin
      Exit('Delphi ' + mKnown.Names.Split([cNameSeparator])[0]);
    end;
  end;
  Result := 'CompilerVersion ' + FloatToStr(ACompilerVersion, TFormatSettings.Invariant);
end;

class function TSupportedVersions.VersionSymbol(ACompilerVersion: Double): string;
begin
  Result := cVersionPrefix + IntToStr(Round(ACompilerVersion * cScale));
end;

class function TSupportedVersions.SymbolValue(const ASymbol: string; ACompilerVersion: Double;
  out AValue: Boolean): Boolean;
var
  mDigits: Integer;
begin
  Result := True;
  if ASymbol = cUnicode then
  begin
    AValue := ACompilerVersion >= cUnicodeSince;
  end
  else if ASymbol = cConditionalExpressions then
  begin
    AValue := ACompilerVersion >= cExpressionsSince;
  end
  else if (Length(ASymbol) > Length(cVersionPrefix)) and ASymbol.StartsWith(cVersionPrefix) and
    TryStrToInt(Copy(ASymbol, Length(cVersionPrefix) + 1, MaxInt), mDigits) then
  begin
    // Delphi 2007 setzt neben VER185 auch das VER180 von Delphi 2006.
    AValue := (ASymbol = VersionSymbol(ACompilerVersion)) or (SameValue(ACompilerVersion, cDelphi2007) and
      (ASymbol = VersionSymbol(cDelphi2006)));
  end
  else
  begin
    Result := False;
  end;
end;

end.
