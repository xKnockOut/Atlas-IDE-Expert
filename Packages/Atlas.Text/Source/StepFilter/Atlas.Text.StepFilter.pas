/// <summary>Schrittfilter beim Hineinspringen (#850): Arten und Muster der Routinen, die F7 überspringt, lesen und
/// normalisieren.</summary>
/// <remarks>
/// Schrittfilter beim Hineinspringen (#850), Teil für Server und Plugin:
/// - Arten eigener Routinen, die F7 überspringt: getters, setters, trivial,
///   operators, emptyConstructors (Bedeutung in Lsp.Internals.StepFilter).
/// - Muster Unit.Klasse.Methode mit * als Platzhalter für beliebig viele
///   Zeichen (auch Punkte), ohne Groß-/Kleinschreibung. Ein Muster darf vorn
///   Teile weglassen: TBasisForm.* passt auf Formulare.TBasisForm.Zeigen, *.Log*
///   auf Protokoll.TProtokoll.LogInfo, TKunde.GetName auf Kunden.TKunde.GetName.
///   Ab einem Punkt heißt: Kunde.GetName passt nicht auf Kunden.TKunde.GetName.
/// - Listen: Arten kommagetrennt (debug.stepFilters.kinds), Muster durch ; oder
///   Zeilen getrennt (debug.stepFilters.patterns), weil Kommas in Typargumenten
///   vorkommen (TDictionary&lt;K,V&gt;.Add).</remarks>
unit Atlas.Text.StepFilter;

interface

uses
  System.SysUtils,
  Atlas.Text.StepFilter.Contract;

type
  TStepFilterKind = Atlas.Text.StepFilter.Contract.TStepFilterKind;
  TStepFilterKinds = Atlas.Text.StepFilter.Contract.TStepFilterKinds;

  TStepFilterNames = class
  public const
    cKindNames: array[TStepFilterKind] of string = ('getters', 'setters', 'trivial', 'operators',
      'emptyConstructors');
    cAllKinds = [Low(TStepFilterKind)..High(TStepFilterKind)];
    cDefaultKinds = [TStepFilterKind.Getters, TStepFilterKind.Trivial];
    cPatternSeparator = ';';
    /// <summary>Höchstens so viele Muster; weitere fallen weg.</summary>
    cMaxPatterns = 200;
  public
    /// <summary>Kommagetrennte Arten; unbekannte fallen weg, '' = keine.</summary>
    class function ParseKinds(const AText: string): TStepFilterKinds; static;
    /// <summary>Arten in fester Reihenfolge, kommagetrennt.</summary>
    class function KindsText(AKinds: TStepFilterKinds): string; static;
    /// <summary>Bereinigt eine Liste von Arten: unbekannte und doppelte fallen weg, Reihenfolge fest wie in
    /// KindsText.</summary>
    class function NormalizeKinds(const AText: string): string; static;
    /// <summary>Art zum Namen (ohne Groß-/Kleinschreibung); False bei unbekanntem.</summary>
    class function TryKind(const AName: string; out AKind: TStepFilterKind): Boolean; static;
    /// <summary>Nicht leer, ohne Leerraum, Steuerzeichen und Trenner, nicht nur aus * und Punkten.</summary>
    class function IsValidPattern(const APattern: string): Boolean; static;
    /// <summary>Muster aus dem Text: getrennt durch ; oder Zeilen, getrimmt, ungültige und doppelte (ohne
    /// Groß-/Kleinschreibung) fallen weg, höchstens MaxPatterns.</summary>
    class function ParsePatterns(const AText: string): TArray<string>; static;
    /// <summary>Muster mit „;“ verbunden, bereinigt wie ParsePatterns (ungültige und doppelte fallen weg).</summary>
    class function PatternsText(const APatterns: TArray<string>): string; static;
    /// <summary>Bereinigt einen Mustertext (mit ; oder Zeilen getrennt) zu einer mit „;“ verbundenen Liste wie
    /// ParsePatterns.</summary>
    class function NormalizePatterns(const AText: string): string; static;
    /// <summary>Passt APattern auf den qualifizierten Namen AName (ganz oder ab einem Punkt)?</summary>
    class function Matches(const APattern, AName: string): Boolean; static;
    /// <summary>Index des ersten passenden Musters; -1 ohne.</summary>
    class function MatchingPattern(const APatterns: TArray<string>; const AName: string): Integer; static;
    /// <summary>Index des Musters, das genau APattern ist (ohne Groß-/Kleinschreibung); -1 ohne.</summary>
    class function IndexOfPattern(const APatterns: TArray<string>; const APattern: string): Integer; static;
    /// <summary>APatterns mit APattern am Ende; unverändert, wenn es schon darin steht oder ungültig ist.</summary>
    class function WithPattern(const APatterns: TArray<string>; const APattern: string): TArray<string>; static;
    /// <summary>APatterns ohne APattern (ohne Groß-/Kleinschreibung).</summary>
    class function WithoutPattern(const APatterns: TArray<string>; const APattern: string): TArray<string>; static;
  end;

implementation

uses
  Atlas.Text.Lines,
  Atlas.Text.Wildcards;

{ TStepFilterNames }

class function TStepFilterNames.ParseKinds(const AText: string): TStepFilterKinds;
var
  mPart: string;
  mKind: TStepFilterKind;
begin
  Result := [];
  for mPart in AText.Split([',', ';']) do
  begin
    if TryKind(mPart, mKind) then
    begin
      Include(Result, mKind);
    end;
  end;
end;

class function TStepFilterNames.KindsText(AKinds: TStepFilterKinds): string;
var
  mKind: TStepFilterKind;
begin
  Result := '';
  for mKind := Low(TStepFilterKind) to High(TStepFilterKind) do
  begin
    if mKind in AKinds then
    begin
      if Result <> '' then
      begin
        Result := Result + ',';
      end;
      Result := Result + cKindNames[mKind];
    end;
  end;
end;

class function TStepFilterNames.NormalizeKinds(const AText: string): string;
begin
  Result := KindsText(ParseKinds(AText));
end;

class function TStepFilterNames.TryKind(const AName: string; out AKind: TStepFilterKind): Boolean;
var
  mKind: TStepFilterKind;
begin
  for mKind := Low(TStepFilterKind) to High(TStepFilterKind) do
  begin
    if SameText(Trim(AName), cKindNames[mKind]) then
    begin
      AKind := mKind;
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TStepFilterNames.IsValidPattern(const APattern: string): Boolean;
var
  mChar: Char;
  mOnlyWild: Boolean;
begin
  Result := False;
  if APattern = '' then
  begin
    Exit;
  end;
  mOnlyWild := True;
  for mChar in APattern do
  begin
    if (mChar <= ' ') or (mChar = cPatternSeparator) or (mChar = '''') or (mChar = '"') then
    begin
      Exit;
    end;
    if (mChar <> '*') and (mChar <> '.') then
    begin
      mOnlyWild := False;
    end;
  end;
  Result := not mOnlyWild;
end;

class function TStepFilterNames.ParsePatterns(const AText: string): TArray<string>;
var
  mPart, mPattern: string;
begin
  Result := nil;
  for mPart in TTextLines.NormalizeLineBreaks(AText, cPatternSeparator).Split([cPatternSeparator]) do
  begin
    mPattern := Trim(mPart);
    if Length(Result) >= cMaxPatterns then
    begin
      Break;
    end;
    if IsValidPattern(mPattern) and (IndexOfPattern(Result, mPattern) < 0) then
    begin
      Result := Result + [mPattern];
    end;
  end;
end;

class function TStepFilterNames.PatternsText(const APatterns: TArray<string>): string;
begin
  Result := string.Join(cPatternSeparator, ParsePatterns(string.Join(cPatternSeparator, APatterns)));
end;

class function TStepFilterNames.NormalizePatterns(const AText: string): string;
begin
  Result := string.Join(cPatternSeparator, ParsePatterns(AText));
end;

class function TStepFilterNames.Matches(const APattern, AName: string): Boolean;
var
  mPattern, mName: string;
  mIndex: Integer;
begin
  Result := False;
  mPattern := UpperCase(Trim(APattern));
  mName := UpperCase(Trim(AName));
  if not IsValidPattern(mPattern) or (mName = '') then
  begin
    Exit;
  end;
  if TTextWildcards.Match(mPattern, mName, False) then
  begin
    Exit(True);
  end;
  // Vorn weggelassene Teile: ab jedem Punkt des Namens neu.
  for mIndex := 1 to Length(mName) - 1 do
  begin
    if (mName[mIndex] = '.') and TTextWildcards.Match(mPattern, Copy(mName, mIndex + 1, MaxInt), False) then
    begin
      Exit(True);
    end;
  end;
end;

class function TStepFilterNames.MatchingPattern(const APatterns: TArray<string>; const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(APatterns) do
  begin
    if Matches(APatterns[mIndex], AName) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

class function TStepFilterNames.IndexOfPattern(const APatterns: TArray<string>; const APattern: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(APatterns) do
  begin
    if SameText(APatterns[mIndex], Trim(APattern)) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

class function TStepFilterNames.WithPattern(const APatterns: TArray<string>;
  const APattern: string): TArray<string>;
begin
  Result := Copy(APatterns);
  if IsValidPattern(Trim(APattern)) and (IndexOfPattern(Result, APattern) < 0) and
    (Length(Result) < cMaxPatterns) then
  begin
    Result := Result + [Trim(APattern)];
  end;
end;

class function TStepFilterNames.WithoutPattern(const APatterns: TArray<string>;
  const APattern: string): TArray<string>;
var
  mItem: string;
begin
  Result := nil;
  for mItem in APatterns do
  begin
    if not SameText(mItem, Trim(APattern)) then
    begin
      Result := Result + [mItem];
    end;
  end;
end;

end.
