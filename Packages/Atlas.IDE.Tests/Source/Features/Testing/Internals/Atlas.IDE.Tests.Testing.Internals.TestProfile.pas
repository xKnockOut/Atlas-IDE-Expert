/// <summary>Steckbrief eines Tests ohne VCL: Anfrage atlas/testProfile, Antwort lesen und Marke „breit“.</summary>
/// <remarks>
/// Steckbrief eines Tests (#2627, statische Fassung) ohne VCL und Open Tools API: Anfrage atlas/testProfile an den
/// Server („Was läuft durch diesen Test?“: Units und Methoden, die die Testmethode an der Schreibmarke bis zur Tiefe
/// erreicht, die umgekehrte Richtung zu „getestet von“, #1778), Antwort lesen und die Marke „breit“ nach der
/// Schwelle tests.profile.wideUnits. Die Analyse ist statisch: Über virtuelle Methoden und Interfaces überschätzt sie,
/// was läuft; die Ausgabe sagt das.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.TestProfile;

interface

uses
  System.SysUtils;

type
  /// <summary>Eine Methode, die der Test erreicht.</summary>
  TAtlasTestProfileMethod = record
    /// <summary>TFoo.Bar bzw. Bar bei Routinen.</summary>
    Name: string;
    /// <summary>Zeile und Spalte des Namens im Kopf, 0-basiert.</summary>
    Line: Integer;
    Character: Integer;
    /// <summary>1 = ruft der Test selbst auf, 2 und mehr = über andere Routinen.</summary>
    Level: Integer;
  end;

  TAtlasTestProfileUnit = record
    UnitName: string;
    FileName: string;
    Methods: TArray<TAtlasTestProfileMethod>;
  end;

  TAtlasTestProfileAnswer = record
    /// <summary>An der Schreibmarke steht eine Methode mit Rumpf.</summary>
    Found: Boolean;
    /// <summary>Unit.Fixture.Methode.</summary>
    TestName: string;
    Depth: Integer;
    Units: TArray<TAtlasTestProfileUnit>;
    /// <summary>Der Server stieß an eine Grenze (Zahl der Methoden, Zeit): Es können Methoden fehlen.</summary>
    Incomplete: Boolean;
    /// <summary>Zahl der Methoden über alle Units.</summary>
    function MethodCount: Integer;
  end;

  TAtlasTestProfile = class
  public const
    cMethod = 'atlas/testProfile';
    /// <summary>So viele Methoden je Unit stehen in der Meldungsansicht; der Rest als eine Zeile „weitere“.</summary>
    cMethodsPerUnit = 25;
  public
    /// <summary>Parameter der Anfrage als JSON: Datei AUri mit dem Text des Editors, Stelle (0-basiert) in der
    /// Testmethode und Tiefe.</summary>
    class function Params(const AUri, AText: string; ALine, ACharacter, ADepth: Integer): string; static;
    /// <summary>Antwort lesen; False, wenn sie kein Objekt ist. AUriToPath macht aus einer URI den Pfad.</summary>
    class function FromJson(const AJson: string; const AUriToPath: TFunc<string, string>;
      out AAnswer: TAtlasTestProfileAnswer): Boolean; static;
    /// <summary>Marke „breit“: Der Test berührt mindestens AThreshold Units.</summary>
    class function IsWide(const AAnswer: TAtlasTestProfileAnswer; AThreshold: Integer): Boolean; static;
    /// <summary>Wie viele Methoden der Unit AUnit die Ausgabe einzeln nennt (höchstens cMethodsPerUnit).</summary>
    class function Shown(const AUnit: TAtlasTestProfileUnit): Integer; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.JSON;

{ TAtlasTestProfileAnswer }

function TAtlasTestProfileAnswer.MethodCount: Integer;
var
  mUnit: TAtlasTestProfileUnit;
begin
  Result := 0;
  for mUnit in Units do
  begin
    Inc(Result, Length(mUnit.Methods));
  end;
end;

{ TAtlasTestProfile }

class function TAtlasTestProfile.Params(const AUri, AText: string; ALine, ACharacter, ADepth: Integer): string;
var
  mParams, mDocument, mPosition: TJSONObject;
begin
  mParams := TJSONObject.Create;
  try
    mDocument := TJSONObject.Create;
    mDocument.AddPair('uri', AUri);
    mParams.AddPair('textDocument', mDocument);
    mParams.AddPair('text', AText);
    mPosition := TJSONObject.Create;
    mPosition.AddPair('line', TJSONNumber.Create(ALine));
    mPosition.AddPair('character', TJSONNumber.Create(ACharacter));
    mParams.AddPair('position', mPosition);
    mParams.AddPair('depth', TJSONNumber.Create(ADepth));
    Result := mParams.ToJSON;
  finally
    mParams.Free;
  end;
end;

function MethodOf(AEntry: TJSONObject): TAtlasTestProfileMethod;
begin
  Result := Default(TAtlasTestProfileMethod);
  Result.Name := AEntry.GetValue<string>('name', '');
  Result.Line := AEntry.GetValue<Integer>('line', 0);
  Result.Character := AEntry.GetValue<Integer>('character', 0);
  Result.Level := AEntry.GetValue<Integer>('level', 1);
end;

function UnitOf(AEntry: TJSONObject; const AUriToPath: TFunc<string, string>): TAtlasTestProfileUnit;
var
  mUri: string;
  mMethods: TJSONArray;
  mItem: TJSONValue;
begin
  Result := Default(TAtlasTestProfileUnit);
  Result.UnitName := AEntry.GetValue<string>('unit', '');
  mUri := AEntry.GetValue<string>('uri', '');
  Result.FileName := mUri;
  if Assigned(AUriToPath) then
  begin
    Result.FileName := AUriToPath(mUri);
  end;
  if not AEntry.TryGetValue<TJSONArray>('methods', mMethods) then
  begin
    Exit;
  end;
  for mItem in mMethods do
  begin
    if mItem is TJSONObject then
    begin
      Result.Methods := Result.Methods + [MethodOf(TJSONObject(mItem))];
    end;
  end;
end;

class function TAtlasTestProfile.FromJson(const AJson: string; const AUriToPath: TFunc<string, string>;
  out AAnswer: TAtlasTestProfileAnswer): Boolean;
var
  mValue, mItem: TJSONValue;
  mRoot: TJSONObject;
  mUnits, mLimits: TJSONArray;
begin
  AAnswer := Default(TAtlasTestProfileAnswer);
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    Result := mValue is TJSONObject;
    if not Result then
    begin
      Exit;
    end;
    mRoot := TJSONObject(mValue);
    AAnswer.Found := mRoot.GetValue<Boolean>('found', False);
    AAnswer.TestName := mRoot.GetValue<string>('test', '');
    AAnswer.Depth := mRoot.GetValue<Integer>('depth', 0);
    if mRoot.TryGetValue<TJSONArray>('limits', mLimits) then
    begin
      AAnswer.Incomplete := mLimits.Count > 0;
    end;
    if not mRoot.TryGetValue<TJSONArray>('units', mUnits) then
    begin
      Exit;
    end;
    for mItem in mUnits do
    begin
      if mItem is TJSONObject then
      begin
        AAnswer.Units := AAnswer.Units + [UnitOf(TJSONObject(mItem), AUriToPath)];
      end;
    end;
  finally
    mValue.Free;
  end;
end;

class function TAtlasTestProfile.IsWide(const AAnswer: TAtlasTestProfileAnswer; AThreshold: Integer): Boolean;
begin
  Result := Length(AAnswer.Units) >= AThreshold;
end;

class function TAtlasTestProfile.Shown(const AUnit: TAtlasTestProfileUnit): Integer;
begin
  Result := Length(AUnit.Methods);
  if Result > cMethodsPerUnit then
  begin
    Result := cMethodsPerUnit;
  end;
end;

end.
