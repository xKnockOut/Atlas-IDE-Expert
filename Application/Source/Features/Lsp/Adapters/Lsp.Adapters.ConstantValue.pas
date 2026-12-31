/// <summary>Befehl atlas.server.constantValue (#2642): Textwert einer Konstanten aus dem Index, etwa die
/// Programmversion für den Release-Wächter des Plugins.</summary>
/// <remarks>
/// Der Release-Wächter des Plugins liest damit die Programmversion, die build.releaseVersionSource als Konstante nennt
/// (Unit.Typ.Name, Unit.Name, Typ.Name oder nur Name), und vergleicht sie mit der Version der Projektoptionen.
/// Argument: [Pfad der Konstanten]; die Schreibweise der Buchstaben zählt nicht, der Pfad muss an einer Namensgrenze
/// beginnen ("Version.cName" passt auf "App.Version.cName", "ersion.cName" nicht). Antwort: {"found": true, "value":
/// "1.2.3", "constant": "App.Version.cProduct"} oder {"found": false, "error": "…"} bei unbekannter, mehrdeutiger oder
/// nicht textlicher Konstante. Gelesen werden Textliterale, #-Zeichen und "+" (wie im Hover,
/// THoverValues.StringValue); eine Konstante, die auf andere Konstanten verweist, hat keinen Textwert. Nur
/// gleichnamige Konstanten mit demselben Wert sind nicht mehrdeutig.</remarks>
unit Lsp.Adapters.ConstantValue;

interface

uses
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  TLspConstantValue = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.constantValue';
    /// <summary>So viele Treffer nennt die Meldung bei einem mehrdeutigen Pfad.</summary>
    cMaxListed = 5;
  private
    FIndex: ISymbolIndex;
    /// <summary>Pfad der Unit, des Typs und des Namens als "Unit.Typ.Name".</summary>
    class function FullName(const ALocation: TSymbolLocation): string; static;
    /// <summary>Endet AFullName an einer Namensgrenze auf APath (ohne Groß-/Kleinschreibung)?</summary>
    class function PathMatches(const AFullName, APath: string): Boolean; static;
    /// <summary>Textwert der Deklaration; False, wenn die Konstante keinen hat.</summary>
    class function TextValue(const ASignature: string; out AValue: string): Boolean; static;
    /// <summary>Konstanten des Index aus geltenden Zweigen, deren voller Name zu APath passt (APath darf mit Unit-
    /// oder Typpräfix kommen; gesucht wird nach dem letzten Teil).</summary>
    function Candidates(const APath: string): TArray<TSymbolLocation>;
    /// <summary>Fehlertext für mehrdeutige Pfade: APath mit den ersten Kandidaten aus ACandidates (höchstens cMaxListed
    /// Namen).</summary>
    function Ambiguity(const APath: string; const ACandidates: TArray<TSymbolLocation>): string;
  public
    /// <summary>Befehl über den Symbolindex AIndex.</summary>
    constructor Create(const AIndex: ISymbolIndex);
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Textwert der Konstanten APath; False mit AError, wenn sie sich nicht bestimmen lässt.</summary>
    function Resolve(const APath: string; out AValue, AConstant, AError: string): Boolean;
    /// <summary>Der Befehl; das Ergebnis gehört dem Aufrufer.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Lsp.Internals.HoverValues;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLspConstantValueText = (NoPath, NoIndex, NotFound, Ambiguous, NotText);

const
  cTexts: array[TLspConstantValueText] of TAtlasText = (
    (De: 'Kein Pfad einer Konstanten angegeben'; En: 'No constant path given'),
    (De: 'Kein Index geladen'; En: 'No index loaded'),
    (De: 'Konstante %s steht nicht im Index'; En: 'Constant %s is not in the index'),
    (De: '%s ist mehrdeutig: %s'; En: '%s is ambiguous: %s'),
    (De: '%s hat keinen Textwert (gelesen werden Textliterale, auch mit +)';
     En: '%s has no text value (text literals are read, also with +)'));

{$SCOPEDENUMS OFF}

{ TLspConstantValue }

constructor TLspConstantValue.Create(const AIndex: ISymbolIndex);
begin
  inherited Create;
  FIndex := AIndex;
end;

procedure TLspConstantValue.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

class function TLspConstantValue.FullName(const ALocation: TSymbolLocation): string;
begin
  Result := ALocation.Symbol.QualifiedName;
  if ALocation.UnitName <> '' then
  begin
    Result := ALocation.UnitName + '.' + Result;
  end;
end;

class function TLspConstantValue.PathMatches(const AFullName, APath: string): Boolean;
var
  mTail: Integer;
begin
  Result := SameText(AFullName, APath);
  if not Result then
  begin
    mTail := Length(AFullName) - Length(APath);
    Result := (mTail > 0) and (AFullName[mTail] = '.') and SameText(Copy(AFullName, mTail + 1, MaxInt), APath);
  end;
end;

class function TLspConstantValue.TextValue(const ASignature: string; out AValue: string): Boolean;
var
  mText: string;
begin
  // StringValue setzt den Text in Hochkommas; sie gehören nicht zum Wert.
  mText := THoverValues.StringValue(THoverValues.ConstantExpression(ASignature));
  Result := Length(mText) >= 2;
  if Result then
  begin
    AValue := Copy(mText, 2, Length(mText) - 2);
  end
  else
  begin
    AValue := '';
  end;
end;

function TLspConstantValue.Candidates(const APath: string): TArray<TSymbolLocation>;
var
  mName: string;
  mLocation: TSymbolLocation;
begin
  Result := nil;
  mName := APath;
  if Pos('.', mName) > 0 then
  begin
    mName := Copy(mName, LastDelimiter('.', mName) + 1, MaxInt);
  end;
  for mLocation in FIndex.FindSymbols(mName) do
  begin
    if (mLocation.Symbol.Kind = TIndexSymbolKind.Constant) and not mLocation.Symbol.Unavailable and
      PathMatches(FullName(mLocation), APath) then
    begin
      Result := Result + [mLocation];
    end;
  end;
end;

function TLspConstantValue.Ambiguity(const APath: string; const ACandidates: TArray<TSymbolLocation>): string;
var
  mNames: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mNames, 0);
  for mIndex := 0 to High(ACandidates) do
  begin
    if mIndex >= cMaxListed then
    begin
      mNames := mNames + ['…'];
      Break;
    end;
    mNames := mNames + [FullName(ACandidates[mIndex])];
  end;
  Result := cTexts[TLspConstantValueText.Ambiguous].Fmt([APath, string.Join(', ', mNames)]);
end;

function TLspConstantValue.Resolve(const APath: string; out AValue, AConstant, AError: string): Boolean;
var
  mPath, mOther: string;
  mFound: TArray<TSymbolLocation>;
  mIndex: Integer;
begin
  AValue := '';
  AConstant := '';
  AError := '';
  mPath := Trim(APath);
  Result := False;
  if mPath = '' then
  begin
    AError := cTexts[TLspConstantValueText.NoPath].Text;
  end
  else if FIndex = nil then
  begin
    AError := cTexts[TLspConstantValueText.NoIndex].Text;
  end
  else
  begin
    mFound := Candidates(mPath);
    if Length(mFound) = 0 then
    begin
      AError := cTexts[TLspConstantValueText.NotFound].Fmt([mPath]);
    end
    else if not TextValue(mFound[0].Symbol.Signature, AValue) then
    begin
      AError := cTexts[TLspConstantValueText.NotText].Fmt([FullName(mFound[0])]);
    end
    else
    begin
      // Gleichnamige Konstanten mit demselben Wert (Zweige unter $IFDEF) sind eindeutig.
      Result := True;
      for mIndex := 1 to High(mFound) do
      begin
        if not (TextValue(mFound[mIndex].Symbol.Signature, mOther) and (mOther = AValue)) then
        begin
          Result := False;
          AError := Ambiguity(mPath, mFound);
          Break;
        end;
      end;
    end;
    if Result then
    begin
      AConstant := FullName(mFound[0]);
    end
    else
    begin
      AValue := '';
    end;
  end;
end;

function TLspConstantValue.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mAnswer: TJSONObject;
  mValue, mConstant, mError: string;
  mFound: Boolean;
begin
  mAnswer := TJSONObject.Create;
  mFound := Resolve(TJsonRead.FirstText(AArguments), mValue, mConstant, mError);
  mAnswer.AddPair('found', TJSONBool.Create(mFound));
  if mFound then
  begin
    mAnswer.AddPair('value', mValue);
    mAnswer.AddPair('constant', mConstant);
  end
  else
  begin
    mAnswer.AddPair('error', mError);
  end;
  Result := mAnswer;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.ConstantValue', cTexts);

end.
