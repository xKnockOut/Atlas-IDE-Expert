/// <summary>Kosten der tatsächlichen Änderung beim Speichern (#2636): Fingerabdruck des interface-Teils und Vergleich
/// zweier Stände.</summary>
/// <remarks>
/// Kosten der tatsächlichen Änderung beim Speichern (#2636), Kern ohne Server und IDE:
/// - Signature bildet aus dem Text einer Unit einen Fingerabdruck "A.B.C" (je 16 Hexziffern): A über die
///   Token des interface-Teils (vom Schlüsselwort interface bis vor implementation, mit Direktiven, ohne
///   Kommentare und Leerraum; Bezeichner und Schlüsselwörter ohne Groß-/Kleinschreibung), B über den
///   implementation-Teil, wenn die Schnittstelle inline-Routinen oder generische Typen enthält (deren Rümpfe
///   bettet der Compiler in andere Units ein, jede Änderung dort gilt also als interface-wirksam; bewusst
///   grob), sonst 0, C über den ganzen implementation-Teil. Programme, Packages und Bibliotheken haben
///   keinen Fingerabdruck (''), ebenso Text ohne interface/implementation.
/// - Compare vergleicht den Fingerabdruck beim letzten Übersetzen (Baseline) mit dem jetzigen: nichts
///   geändert, nur implementation oder interface. Ohne Baseline ist der Stand unbekannt (Unknown).
///   Grenze: Include-Dateien ({$I x.inc}) im interface sieht der Vergleich nicht.
/// - Cost vereinigt die Neuübersetzungen mehrerer geänderter Units (jede Unit einmal, auch wenn mehrere
///   geänderte sie auslösen; eine geänderte Unit zählt nur, wenn eine andere geänderte sie neu übersetzen
///   lässt) und nennt die ersten Namen; AllFiles enthält zusätzlich die geänderten selbst.
/// - TRecompileEstimate schätzt die Zeit aus gemessenen Builds (Dauer, neu übersetzte Units, deren Zeilen):
///   Zeit je Zeile, wenn Messungen und Menge Zeilen kennen, sonst Zeit je Unit. Bei großer Streuung der
///   Messwerte (Variationskoeffizient über cMaxSpread) nennt sie nur die Stufe (Level), keine Sekunden.
///   Ohne Messung gibt es keine Zeit.</remarks>
unit Atlas.Common.Architecture.InterfaceChange;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Architecture.UsesGraph;

{$SCOPEDENUMS ON}

type
  TInterfaceChangeKind = (Unknown, Unchanged, ImplementationOnly, InterfaceChanged);

  /// <summary>Grobe Stufe der Kosten, wenn keine Sekunden angegeben werden.</summary>
  TRecompileLevel = (Light, Moderate, Heavy);

  /// <summary>Ein gemessener Build: Dauer, neu übersetzte Units und deren Zeilen (0 = unbekannt).</summary>
  TRecompileMeasure = record
    DurationMs: Int64;
    Units: Integer;
    Lines: Int64;
  end;

  TRecompileEstimate = record
    /// <summary>Mindestens eine brauchbare Messung lag vor.</summary>
    Known: Boolean;
    /// <summary>Sekunden dürfen genannt werden (Streuung klein genug).</summary>
    Reliable: Boolean;
    /// <summary>Geschätzte Zeit in Millisekunden; 0 ohne Messung.</summary>
    Milliseconds: Int64;
    Level: TRecompileLevel;
    /// <summary>Zahl der Messungen, aus denen geschätzt wurde.</summary>
    Samples: Integer;
    /// <summary>Grundlage: Zeit je Zeile (True) oder je Unit (False).</summary>
    ByLines: Boolean;
  end;

  TInterfaceChangeCost = record
    /// <summary>Geänderte Dateien, deren interface-Teil sich geändert hat und die der Graph kennt.</summary>
    Files: TArray<string>;
    /// <summary>Units, die neu übersetzt werden (vereinigt; eine geänderte nur, wenn eine andere geänderte sie
    /// auslöst).</summary>
    RecompileCount: Integer;
    /// <summary>Die ersten davon nach Name.</summary>
    Units: TArray<string>;
    /// <summary>Dateien aller neu übersetzten Units samt der geänderten (für die Zeilenzahl).</summary>
    AllFiles: TArray<string>;
  end;

  /// <summary>Schlüssel dessen, was andere Units von einer Unit sehen (#3957, Befund-Cache).</summary>
  TInterfaceKeys = record
    /// <summary>Was der Compiler und die Prüfregeln über uses sehen, samt den Rümpfen von inline-Routinen und
    /// generischen Typen (TInterfaceChanges.VisibleKey).</summary>
    Visible: string;
    /// <summary>Was die Unit deklariert, ohne Rümpfe: Text bis vor implementation und alle Direktiven danach
    /// (Formularressourcen, bedingte Symbole); ohne interface/implementation der ganze Text.</summary>
    Declarations: string;
  end;

  TInterfaceChanges = class
  public const
    /// <summary>Über diesem Variationskoeffizienten der Messwerte nennt die Schätzung nur eine Stufe.</summary>
    cMaxSpread = 0.75;
    /// <summary>Stufengrenzen in Millisekunden: darunter niedrig, darunter mittel, sonst hoch.</summary>
    cLowMs = 5000;
    cMediumMs = 30000;
  public
    /// <summary>Fingerabdruck der Unit in AText; '' für Programme, Packages, Bibliotheken und Text ohne Teile.
    /// </summary>
    class function Signature(const AText: string): string; static;
    /// <summary>Schlüssel dessen, was andere Units von einer Unit sehen (#3957, Befund-Cache): SHA-256 über den Text
    /// bis vor implementation samt Kopf, Kommentaren und Leerraum (XML-Doku und Begründungen liest der Index). Enthält
    /// die Schnittstelle inline-Routinen oder generische Typen (deren Rümpfe andere Units sehen), oder fehlen
    /// interface/implementation (Programm, Package, unvollständiger Text), über den ganzen Text.</summary>
    class function VisibleKey(const AText: string): string; static;
    /// <summary>VisibleKey und der Schlüssel der Deklarationen von AText aus einem Durchgang.</summary>
    class function KeysOf(const AText: string): TInterfaceKeys; static;
    /// <summary>Art der Änderung zwischen zwei Fingerabdrücken aus Signature: Unknown, wenn einer leer oder nicht
    /// dreiteilig ist; InterfaceChanged bei anderem interface-Teil, ImplementationOnly bei nur anderer implementation,
    /// sonst Unchanged.</summary>
    class function Compare(const ABaseline, ACurrent: string): TInterfaceChangeKind; static;
    /// <summary>Vereinigte Neuübersetzungen der Dateien in AFiles (je Datei aus dem Graphen; unbekannte werden
    /// übergangen); höchstens ALimit Namen.</summary>
    class function Cost(AGraph: TUsesGraph; const AFiles: TArray<string>; ALimit: Integer): TInterfaceChangeCost;
      static;
    /// <summary>Zeit für ACount Units mit ALines Zeilen (0 = unbekannt) aus den Messungen.</summary>
    class function Estimate(const AMeasures: TArray<TRecompileMeasure>; ACount: Integer; ALines: Int64):
      TRecompileEstimate; static;
    /// <summary>Stufe zu AMilliseconds: unter cLowMs niedrig, unter cMediumMs mittel, sonst hoch.</summary>
    class function LevelOf(AMilliseconds: Int64): TRecompileLevel; static;
    /// <summary>JSON-Name der Stufe: "low", "medium" oder "high".</summary>
    class function LevelName(ALevel: TRecompileLevel): string; static;
    /// <summary>JSON-Name der Änderungsart: "unknown", "unchanged", "implementation" oder "interface".</summary>
    class function KindName(AKind: TInterfaceChangeKind): string; static;
    /// <summary>Schätzung als neues JSON-Objekt (gehört dem Aufrufer): nur "known" ohne Messungen, sonst Stufe, Zahl
    /// der Messungen und Grundlage; "milliseconds" nur bei verlässlicher Schätzung.</summary>
    class function EstimateToJson(const AEstimate: TRecompileEstimate): TJSONObject; static;
    /// <summary>Messungen aus [{"durationMs", "units", "lines"}]; ungültige Einträge entfallen.</summary>
    class function MeasuresFromJson(const AValue: TJSONValue): TArray<TRecompileMeasure>; static;
  end;

implementation

uses
  System.Math,
  System.Hash,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.Json,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer;

type
  /// <summary>Zwei 32-Bit-Zähler über die Token; kein Überlauf, weil jeder Schritt in UInt64 mit mod rechnet.</summary>
  TTokenHash = record
    A, B: UInt64;
    procedure Reset;
    procedure Add(const AText: string);
    function ToText: string;
  end;

const
  cModulusA = 4294967291;
  cModulusB = 4294967279;

procedure TTokenHash.Reset;
begin
  A := 5381;
  B := 52711;
end;

procedure TTokenHash.Add(const AText: string);
var
  mIndex: Integer;
begin
  for mIndex := 1 to Length(AText) do
  begin
    A := (A * 33 + Ord(AText[mIndex])) mod cModulusA;
    B := (B * 131 + Ord(AText[mIndex]) + 7) mod cModulusB;
  end;
  // Trenner, damit "ab" "c" von "a" "bc" unterscheidbar bleibt.
  A := (A * 33 + 1) mod cModulusA;
  B := (B * 131 + 1) mod cModulusB;
end;

function TTokenHash.ToText: string;
begin
  Result := IntToHex(A, 8) + IntToHex(B, 8);
end;

function Significant(const AToken: TPascalToken): Boolean;
begin
  Result := not (AToken.Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Unknown]);
end;

/// <summary>Text des Tokens für den Fingerabdruck: Wörter ohne Groß-/Kleinschreibung.</summary>
function HashText(const AToken: TPascalToken): string;
begin
  Result := AToken.Text;
  if AToken.Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword, TPascalTokenKind.Directive] then
  begin
    Result := LowerCase(Result);
  end;
end;

/// <summary>Stellen des unit-Kopfes: Index von interface und implementation (-1 ohne).</summary>
procedure FindParts(const ATokens: TArray<TPascalToken>; out AInterface, AImplementation: Integer);
var
  mIndex, mStart: Integer;
begin
  AInterface := -1;
  AImplementation := -1;
  mIndex := 0;
  while (mIndex <= High(ATokens)) and not ((ATokens[mIndex].Kind = TPascalTokenKind.Keyword) and
    (ATokens[mIndex].IsKeyword('unit') or ATokens[mIndex].IsKeyword('program') or
    ATokens[mIndex].IsKeyword('library') or ATokens[mIndex].IsKeyword('package'))) do
  begin
    Inc(mIndex);
  end;
  if (mIndex > High(ATokens)) or not ATokens[mIndex].IsKeyword('unit') then
  begin
    Exit;
  end;
  for mStart := mIndex + 1 to High(ATokens) do
  begin
    if (AInterface < 0) and ATokens[mStart].IsKeyword('interface') then
    begin
      AInterface := mStart;
    end
    else if (AInterface >= 0) and ATokens[mStart].IsKeyword('implementation') then
    begin
      AImplementation := mStart;
      Break;
    end;
  end;
end;

/// <summary>Enthält die Schnittstelle inline oder einen generischen Typ ("Name&lt;")?</summary>
function HasEmbeddedBodies(const ATokens: TArray<TPascalToken>; AFrom, ATo: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := AFrom to ATo - 1 do
  begin
    if ATokens[mIndex].IsKeyword('inline') then
    begin
      Exit(True);
    end;
    if (mIndex > AFrom) and ATokens[mIndex].IsSymbol('<') and
      (ATokens[mIndex - 1].Kind = TPascalTokenKind.Identifier) then
    begin
      Exit(True);
    end;
  end;
end;

function HashRange(const ATokens: TArray<TPascalToken>; AFrom, ATo: Integer): string;
var
  mHash: TTokenHash;
  mIndex: Integer;
begin
  mHash.Reset;
  for mIndex := AFrom to ATo do
  begin
    if Significant(ATokens[mIndex]) then
    begin
      mHash.Add(HashText(ATokens[mIndex]));
    end;
  end;
  Result := mHash.ToText;
end;

{ TInterfaceChanges }

class function TInterfaceChanges.Signature(const AText: string): string;
var
  mTokens: TArray<TPascalToken>;
  mInterface, mImplementation: Integer;
  mBodies: string;
begin
  Result := '';
  mTokens := TPascalLexer.Tokenize(AText);
  FindParts(mTokens, mInterface, mImplementation);
  if (mInterface < 0) or (mImplementation < 0) then
  begin
    Exit;
  end;
  mBodies := '0';
  if HasEmbeddedBodies(mTokens, mInterface, mImplementation) then
  begin
    mBodies := HashRange(mTokens, mImplementation + 1, High(mTokens));
  end;
  Result := HashRange(mTokens, mInterface, mImplementation - 1) + '.' + mBodies + '.' +
    HashRange(mTokens, mImplementation + 1, High(mTokens));
end;

class function TInterfaceChanges.VisibleKey(const AText: string): string;
begin
  Result := KeysOf(AText).Visible;
end;

/// <summary>Die Direktiven in ATokens ab AFrom, je Direktive eine Zeile.</summary>
function DirectivesFrom(const ATokens: TArray<TPascalToken>; AFrom: Integer): string;
var
  mBuilder: TStringBuilder;
  mIndex: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    for mIndex := AFrom to High(ATokens) do
    begin
      if ATokens[mIndex].Kind = TPascalTokenKind.Directive then
      begin
        mBuilder.Append(ATokens[mIndex].Text).Append(#10);
      end;
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TInterfaceChanges.KeysOf(const AText: string): TInterfaceKeys;
var
  mTokens: TArray<TPascalToken>;
  mInterface, mImplementation: Integer;
  mHead: string;
begin
  mTokens := TPascalLexer.Tokenize(AText);
  FindParts(mTokens, mInterface, mImplementation);
  if (mInterface < 0) or (mImplementation < 0) then
  begin
    Result.Visible := THashSHA2.GetHashString(AText);
    Result.Declarations := Result.Visible;
    Exit;
  end;
  mHead := Copy(AText, 1, mTokens[mImplementation].Offset);
  Result.Declarations := THashSHA2.GetHashString(mHead + DirectivesFrom(mTokens, mImplementation));
  if HasEmbeddedBodies(mTokens, mInterface, mImplementation) then
  begin
    Result.Visible := THashSHA2.GetHashString(AText);
  end
  else
  begin
    Result.Visible := THashSHA2.GetHashString(mHead);
  end;
end;

class function TInterfaceChanges.Compare(const ABaseline, ACurrent: string): TInterfaceChangeKind;
var
  mOld, mNew: TArray<string>;
begin
  Result := TInterfaceChangeKind.Unknown;
  if (ABaseline = '') or (ACurrent = '') then
  begin
    Exit;
  end;
  mOld := ABaseline.Split(['.']);
  mNew := ACurrent.Split(['.']);
  if (Length(mOld) <> 3) or (Length(mNew) <> 3) then
  begin
    Exit;
  end;
  if (mOld[0] <> mNew[0]) or (mOld[1] <> mNew[1]) then
  begin
    Result := TInterfaceChangeKind.InterfaceChanged;
  end
  else if mOld[2] <> mNew[2] then
  begin
    Result := TInterfaceChangeKind.ImplementationOnly;
  end
  else
  begin
    Result := TInterfaceChangeKind.Unchanged;
  end;
end;

class function TInterfaceChanges.Cost(AGraph: TUsesGraph; const AFiles: TArray<string>; ALimit: Integer):
  TInterfaceChangeCost;
var
  mRecompile, mAll: TArray<Boolean>;
  mFile: string;
  mNode, mIndex: Integer;
  mNames: TArray<string>;
begin
  Result := Default(TInterfaceChangeCost);
  SetLength(mRecompile, AGraph.NodeCount);
  SetLength(mAll, AGraph.NodeCount);
  for mFile in AFiles do
  begin
    mNode := AGraph.IndexOfFile(mFile);
    if mNode < 0 then
    begin
      Continue;
    end;
    Result.Files := Result.Files + [AGraph.Node(mNode).FileName];
    mAll[mNode] := True;
    for mIndex in AGraph.RecompileSet(mNode) do
    begin
      mRecompile[mIndex] := True;
      mAll[mIndex] := True;
    end;
  end;
  mNames := nil;
  for mIndex := 0 to High(mAll) do
  begin
    if mAll[mIndex] then
    begin
      Result.AllFiles := Result.AllFiles + [AGraph.Node(mIndex).FileName];
    end;
    if mRecompile[mIndex] then
    begin
      mNames := mNames + [AGraph.Node(mIndex).UnitName];
    end;
  end;
  // Die Namen nach Name sortieren: Die Reihenfolge der Knoten ist die des Einlesens.
  TArray.Sort<string>(mNames, TComparer<string>.Construct(
    function(const ALeft, ARight: string): Integer
    begin
      Result := CompareText(ALeft, ARight);
      if Result = 0 then
      begin
        Result := CompareStr(ALeft, ARight);
      end;
    end));
  Result.RecompileCount := Length(mNames);
  Result.Units := Copy(mNames, 0, Min(Max(ALimit, 0), Length(mNames)));
end;

class function TInterfaceChanges.LevelOf(AMilliseconds: Int64): TRecompileLevel;
begin
  Result := TRecompileLevel.Heavy;
  if AMilliseconds < cLowMs then
  begin
    Result := TRecompileLevel.Light;
  end
  else if AMilliseconds < cMediumMs then
  begin
    Result := TRecompileLevel.Moderate;
  end;
end;

/// <summary>Variationskoeffizient der Werte (Standardabweichung durch Mittelwert); 0 bei weniger als zwei.</summary>
function Spread(const AValues: TArray<Double>): Double;
var
  mMean, mSum: Double;
  mValue: Double;
begin
  Result := 0;
  if Length(AValues) < 2 then
  begin
    Exit;
  end;
  mMean := 0;
  for mValue in AValues do
  begin
    mMean := mMean + mValue;
  end;
  mMean := mMean / Length(AValues);
  if mMean <= 0 then
  begin
    Exit;
  end;
  mSum := 0;
  for mValue in AValues do
  begin
    mSum := mSum + Sqr(mValue - mMean);
  end;
  Result := Sqrt(mSum / Length(AValues)) / mMean;
end;

/// <summary>Zeit je Einheit (Zeile oder Unit) aus den Messungen mit Einheiten; AByLines wählt Zeilen.</summary>
function RatesOf(const AMeasures: TArray<TRecompileMeasure>; AByLines: Boolean; out ASamples: TArray<Double>;
  out ATotalMs, ATotalUnits: Double): Boolean;
var
  mMeasure: TRecompileMeasure;
  mCount: Int64;
begin
  ASamples := nil;
  ATotalMs := 0;
  ATotalUnits := 0;
  for mMeasure in AMeasures do
  begin
    mCount := mMeasure.Units;
    if AByLines then
    begin
      mCount := mMeasure.Lines;
    end;
    if (mMeasure.DurationMs <= 0) or (mCount <= 0) then
    begin
      Continue;
    end;
    ASamples := ASamples + [mMeasure.DurationMs / mCount];
    ATotalMs := ATotalMs + mMeasure.DurationMs;
    ATotalUnits := ATotalUnits + mCount;
  end;
  Result := Length(ASamples) > 0;
end;

class function TInterfaceChanges.Estimate(const AMeasures: TArray<TRecompileMeasure>; ACount: Integer;
  ALines: Int64): TRecompileEstimate;
var
  mSamples: TArray<Double>;
  mMs, mUnits: Double;
  mByLines: Boolean;
begin
  Result := Default(TRecompileEstimate);
  if ACount <= 0 then
  begin
    Exit;
  end;
  // Zeilen nur, wenn auch die Menge Zeilen kennt; sonst je Unit.
  mByLines := (ALines > 0) and RatesOf(AMeasures, True, mSamples, mMs, mUnits);
  if not mByLines and not RatesOf(AMeasures, False, mSamples, mMs, mUnits) then
  begin
    Exit;
  end;
  Result.Known := True;
  Result.ByLines := mByLines;
  Result.Samples := Length(mSamples);
  if mByLines then
  begin
    Result.Milliseconds := Round(ALines * (mMs / mUnits));
  end
  else
  begin
    Result.Milliseconds := Round(ACount * (mMs / mUnits));
  end;
  Result.Level := LevelOf(Result.Milliseconds);
  Result.Reliable := Spread(mSamples) <= cMaxSpread;
end;

class function TInterfaceChanges.LevelName(ALevel: TRecompileLevel): string;
begin
  Result := '';
  case ALevel of
    TRecompileLevel.Light:
    begin
      Result := 'low';
    end;
    TRecompileLevel.Moderate:
    begin
      Result := 'medium';
    end;
    TRecompileLevel.Heavy:
    begin
      Result := 'high';
    end;
  end;
end;

class function TInterfaceChanges.KindName(AKind: TInterfaceChangeKind): string;
begin
  Result := '';
  case AKind of
    TInterfaceChangeKind.Unknown:
    begin
      Result := 'unknown';
    end;
    TInterfaceChangeKind.Unchanged:
    begin
      Result := 'unchanged';
    end;
    TInterfaceChangeKind.ImplementationOnly:
    begin
      Result := 'implementation';
    end;
    TInterfaceChangeKind.InterfaceChanged:
    begin
      Result := 'interface';
    end;
  end;
end;

class function TInterfaceChanges.EstimateToJson(const AEstimate: TRecompileEstimate): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('known', TJSONBool.Create(AEstimate.Known));
  if not AEstimate.Known then
  begin
    Exit;
  end;
  Result.AddPair('reliable', TJSONBool.Create(AEstimate.Reliable));
  Result.AddPair('level', LevelName(AEstimate.Level));
  Result.AddPair('samples', TJSONNumber.Create(AEstimate.Samples));
  Result.AddPair('basis', TJSONString.Create(IfThen(AEstimate.ByLines, 'lines', 'units')));
  // Sekunden nur, wenn die Messwerte nicht zu stark streuen.
  if AEstimate.Reliable then
  begin
    Result.AddPair('milliseconds', TJSONNumber.Create(AEstimate.Milliseconds));
  end;
end;

class function TInterfaceChanges.MeasuresFromJson(const AValue: TJSONValue): TArray<TRecompileMeasure>;
var
  mItem: TJSONValue;
  mMeasure: TRecompileMeasure;
  mNumber: Int64;
begin
  Result := nil;
  if not (AValue is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(AValue) do
  begin
    if not (mItem is TJSONObject) then
    begin
      Continue;
    end;
    mMeasure := Default(TRecompileMeasure);
    if TJsonRead.TryInt64(TJSONObject(mItem), 'durationMs', mNumber) then
    begin
      mMeasure.DurationMs := mNumber;
    end;
    if TJsonRead.TryInt64(TJSONObject(mItem), 'units', mNumber) then
    begin
      mMeasure.Units := Integer(Min(mNumber, MaxInt));
    end;
    if TJsonRead.TryInt64(TJSONObject(mItem), 'lines', mNumber) then
    begin
      mMeasure.Lines := mNumber;
    end;
    if (mMeasure.DurationMs > 0) and ((mMeasure.Units > 0) or (mMeasure.Lines > 0)) then
    begin
      Result := Result + [mMeasure];
    end;
  end;
end;

end.
