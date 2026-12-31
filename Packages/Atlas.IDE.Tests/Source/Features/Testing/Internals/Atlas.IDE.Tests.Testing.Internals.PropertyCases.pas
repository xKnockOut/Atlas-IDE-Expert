/// <summary>Verkleinerte Fälle von Eigenschaftsprüfungen ohne IDE und VCL: Meldung lesen und Fall übernehmen.</summary>
/// <remarks>
/// Verkleinerte Fälle von Eigenschaftsprüfungen (#2629) ohne IDE und VCL:
/// - Meldung lesen: Schlägt eine Prüfung der Vorlage Atlas.Testing.Properties fehl, endet die Meldung des Tests mit der
///   Zeile „##atlas-property seed=… runs=… shrinks=… pinned=… type=… case=…“: Startwert, Läufe, Schritte beim
///   Verkleinern, ob der Fall mit TProperty.Pin festgehalten war, Typname des Erzeugers und der kleinste Fall als
///   Pascal-Ausdruck. Ein Fall, der schon festgehalten war (pinned=1), ist kein neuer.
/// - Übernehmen: Anfrage an atlas.server.propertyCase [uri, zeile, typ, fall] bauen und die Antwort
///   ({uri, method, edit, reason}) lesen; der Server legt neben der Testmethode der Eigenschaft eine Methode an, die
///   den Fall mit TProperty.Pin festhält.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.PropertyCases;

interface

uses
  System.SysUtils,
  Atlas.Text.TestResults;

type
  /// <summary>Der verkleinerte Fall aus der Meldung eines Tests.</summary>
  TAtlasPropertyCase = record
    Seed: Int64;
    Runs: Integer;
    Shrinks: Integer;
    /// <summary>Der Fall kam schon von TProperty.Pin.</summary>
    Pinned: Boolean;
    /// <summary>Typname des Erzeugers, etwa string oder TArray&lt;Integer&gt;.</summary>
    TypeName: string;
    /// <summary>Der Fall als Pascal-Ausdruck; eine Zeile.</summary>
    CaseText: string;
  end;

  /// <summary>Antwort von atlas.server.propertyCase.</summary>
  TAtlasPropertyApplied = record
    Uri: string;
    /// <summary>Name der neuen Testmethode.</summary>
    Method: string;
    /// <summary>WorkspaceEdit als JSON; '' wenn nicht geschrieben werden kann.</summary>
    EditJson: string;
    Reason: string;
  end;

  TAtlasPropertyCases = class
  public const
    cMarker = '##atlas-property';
    cCommand = 'atlas.server.propertyCase';
    cTimeoutMs = 15000;
  public
    /// <summary>Der Fall in der letzten Zeile mit der Marke in AMessage; False ohne Marke oder unlesbar.</summary>
    class function Find(const AMessage: string; out ACase: TAtlasPropertyCase): Boolean; static;
    /// <summary>Der erste Fehlschlag in AResults mit einem neuen Fall (nicht schon festgehalten); False ohne.
    /// </summary>
    class function FindIn(const AResults: TArray<TTestCaseResult>; out ACase: TAtlasPropertyCase): Boolean; static;
    /// <summary>Argumente der Übernahme: [uri, zeile, typ, fall]; ALine ist 0-basiert.</summary>
    class function ApplyJson(const AUri: string; ALine: Integer; const ACase: TAtlasPropertyCase): string; static;
    /// <summary>Antwort der Übernahme; False bei unlesbar.</summary>
    class function ParseApplied(const AJson: string; out AApplied: TAtlasPropertyApplied): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  System.JSON,
  Atlas.Text.Json;

{$SCOPEDENUMS ON}

type
  /// <summary>Felder mit Zahlen in der Zeile ##atlas-property, in der Reihenfolge von cNumberKeys.</summary>
  TNumberKey = (Seed, Runs, Shrinks, Pinned);

const
  cCaseKey = ' case=';
  cTypeKey = ' type=';
  cNumberKeys: array[TNumberKey] of string = ('seed', 'runs', 'shrinks', 'pinned');

/// <summary>Letzte Zeile von AMessage, die mit der Marke beginnt (Einrückung zählt nicht); '' ohne.</summary>
function MarkerLine(const AMessage: string): string;
var
  mLines: TArray<string>;
  mIndex: Integer;
  mLine: string;
begin
  Result := '';
  mLines := AMessage.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
  for mIndex := High(mLines) downto 0 do
  begin
    mLine := Trim(mLines[mIndex]);
    if StartsStr(TAtlasPropertyCases.cMarker + ' ', mLine) then
    begin
      Exit(mLine);
    end;
  end;
end;

/// <summary>Zahlen der Felder seed, runs, shrinks und pinned aus AHead („seed=1 runs=2 shrinks=3 pinned=0“).</summary>
function NumbersRead(const AHead: string; var ACase: TAtlasPropertyCase): Boolean;
var
  mPart: string;
  mPair: TArray<string>;
  mValue: Int64;
  mSeen: set of TNumberKey;
  mIndex: Integer;
  mKey: TNumberKey;
begin
  mSeen := [];
  for mPart in AHead.Split([' '], TStringSplitOptions.ExcludeEmpty) do
  begin
    mPair := mPart.Split(['=']);
    mIndex := IndexText(mPair[0], cNumberKeys);
    if (Length(mPair) <> 2) or not TryStrToInt64(mPair[1], mValue) or (mIndex < 0) then
    begin
      Exit(False);
    end;
    mKey := TNumberKey(mIndex);
    case mKey of
      TNumberKey.Seed: ACase.Seed := mValue;
      TNumberKey.Runs: ACase.Runs := Integer(mValue);
      TNumberKey.Shrinks: ACase.Shrinks := Integer(mValue);
      TNumberKey.Pinned: ACase.Pinned := mValue <> 0;
    end;
    Include(mSeen, mKey);
  end;
  Result := mSeen = [Low(TNumberKey)..High(TNumberKey)];
end;

{ TAtlasPropertyCases }

class function TAtlasPropertyCases.Find(const AMessage: string; out ACase: TAtlasPropertyCase): Boolean;
var
  mRest, mHead: string;
  mCaseAt, mTypeAt: Integer;
begin
  ACase := Default(TAtlasPropertyCase);
  mRest := MarkerLine(AMessage);
  if mRest = '' then
  begin
    Exit(False);
  end;
  mRest := Copy(mRest, Length(cMarker) + 1, MaxInt);
  mCaseAt := Pos(cCaseKey, mRest);
  mTypeAt := Pos(cTypeKey, mRest);
  if (mCaseAt = 0) or (mTypeAt = 0) or (mTypeAt > mCaseAt) then
  begin
    Exit(False);
  end;
  mHead := Copy(mRest, 1, mTypeAt - 1);
  ACase.TypeName := Trim(Copy(mRest, mTypeAt + Length(cTypeKey), mCaseAt - mTypeAt - Length(cTypeKey)));
  ACase.CaseText := Trim(Copy(mRest, mCaseAt + Length(cCaseKey), MaxInt));
  Result := NumbersRead(mHead, ACase) and (ACase.TypeName <> '') and (ACase.CaseText <> '');
end;

class function TAtlasPropertyCases.FindIn(const AResults: TArray<TTestCaseResult>;
  out ACase: TAtlasPropertyCase): Boolean;
var
  mResult: TTestCaseResult;
begin
  ACase := Default(TAtlasPropertyCase);
  for mResult in AResults do
  begin
    if mResult.IsFailure and Find(mResult.Message, ACase) and not ACase.Pinned then
    begin
      Exit(True);
    end;
  end;
  ACase := Default(TAtlasPropertyCase);
  Result := False;
end;

class function TAtlasPropertyCases.ApplyJson(const AUri: string; ALine: Integer; const ACase: TAtlasPropertyCase):
  string;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.Add(AUri);
    mArguments.Add(ALine);
    mArguments.Add(ACase.TypeName);
    mArguments.Add(ACase.CaseText);
    Result := mArguments.ToJSON([]);
  finally
    mArguments.Free;
  end;
end;

class function TAtlasPropertyCases.ParseApplied(const AJson: string; out AApplied: TAtlasPropertyApplied): Boolean;
var
  mValue, mEdit: TJSONValue;
  mObject: TJSONObject;
begin
  AApplied := Default(TAtlasPropertyApplied);
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    Result := mValue is TJSONObject;
    if not Result then
    begin
      Exit;
    end;
    mObject := TJSONObject(mValue);
    AApplied.Uri := TJsonRead.Text(mObject, 'uri');
    AApplied.Method := TJsonRead.Text(mObject, 'method');
    AApplied.Reason := TJsonRead.Text(mObject, 'reason');
    mEdit := mObject.GetValue('edit');
    if mEdit is TJSONObject then
    begin
      AApplied.EditJson := mEdit.ToJSON([]);
    end;
  finally
    mValue.Free;
  end;
end;

end.
