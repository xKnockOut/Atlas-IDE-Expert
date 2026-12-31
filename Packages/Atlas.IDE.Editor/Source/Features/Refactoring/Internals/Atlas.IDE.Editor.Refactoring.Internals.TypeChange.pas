/// <summary>Eingabe von „Typ ändern …“ ohne VCL: Antwort des Servers lesen und das Argument für die Änderung
/// bauen.</summary>
/// <remarks>
/// Eingabe von „Typ ändern …“ (#2153) ohne VCL: liest die Antwort von
/// atlas.server.changeType.prepare (Deklaration, alter Typ, Kandidaten samt
/// Fundort und ob wählbar, Stellen zum Prüfen) und baut das Argument für
/// atlas.server.changeType ({"newType", "members"}). Wählbar sind nur Kandidaten
/// mit "enabled"; weitere Köpfe derselben Routine folgen ihrer Deklaration.
/// Abgewählte Kandidaten beenden beim Server die Ausbreitung. Die Liste der
/// Stellen zum Prüfen kommt auch in der Antwort des Befehls und wird gleich
/// gelesen.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.TypeChange;

interface

uses
  System.JSON;

type
  /// <summary>Deklaration, deren Typ sich mit ändert; Zeile und Spalte 0-basiert.</summary>
  TAtlasTypeChangeCandidate = record
    Id: Integer;
    Name: string;
    Kind: string;
    Uri: string;
    Line: Integer;
    Character: Integer;
    /// <summary>Zeile der Deklaration zur Anzeige.</summary>
    Text: string;
    Checked: Boolean;
    Enabled: Boolean;
    /// <summary>Bei nicht wählbaren: welcher Deklaration sie folgen; '' sonst.</summary>
    Reason: string;
  end;

  /// <summary>Stelle, die nicht geändert wird und geprüft werden sollte (Ziel mit festem Typ, Compilerregel).
  /// </summary>
  TAtlasTypeChangeIssue = record
    Uri: string;
    Line: Integer;
    Text: string;
    Reason: string;
    /// <summary>Regel, die nach der Änderung anschlagen würde; '' ohne.</summary>
    Rule: string;
  end;

  TAtlasTypeChangePlan = record
  public
    Name: string;
    Kind: string;
    OldType: string;
    Candidates: TArray<TAtlasTypeChangeCandidate>;
    Issues: TArray<TAtlasTypeChangeIssue>;
    /// <summary>Aus der Antwort von prepare; ohne Objekt ein leerer Plan.</summary>
    class function FromJson(AValue: TJSONValue): TAtlasTypeChangePlan; static;
    /// <summary>Stellen zum Prüfen aus AReply ("issues"); ohne Liste leer.</summary>
    class function IssuesOf(AReply: TJSONObject): TArray<TAtlasTypeChangeIssue>; static;
    /// <summary>Stellen der wählbaren Kandidaten in Candidates, in ihrer Reihenfolge.</summary>
    function Choosable: TArray<Integer>;
    /// <summary>Ist ANewType (ohne Rand) ein anderer Typ als der alte? Leer ist es nie.</summary>
    function IsNewType(const ANewType: string): Boolean;
    /// <summary>{"newType", "members"}: AChosen je wählbarem Kandidaten (Choosable); fehlende Einträge zählen als
    /// gewählt. Der Aufrufer übernimmt das Objekt.</summary>
    function RequestJson(const ANewType: string; const AChosen: TArray<Boolean>): TJSONObject;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json;

function CandidateOf(AItem: TJSONObject): TAtlasTypeChangeCandidate;
begin
  Result := Default(TAtlasTypeChangeCandidate);
  Result.Id := TJsonRead.IntOr(AItem, 'id', -1);
  Result.Name := TJsonRead.Text(AItem, 'name');
  Result.Kind := TJsonRead.Text(AItem, 'kind');
  Result.Uri := TJsonRead.Text(AItem, 'uri');
  Result.Line := TJsonRead.Int(AItem, 'line');
  Result.Character := TJsonRead.Int(AItem, 'character');
  Result.Text := Trim(TJsonRead.Text(AItem, 'text'));
  Result.Enabled := TJsonRead.FlagOr(AItem, 'enabled', True);
  Result.Checked := TJsonRead.FlagOr(AItem, 'checked', True);
  Result.Reason := TJsonRead.Text(AItem, 'reason');
end;

function IssueOf(AItem: TJSONObject): TAtlasTypeChangeIssue;
begin
  Result := Default(TAtlasTypeChangeIssue);
  Result.Uri := TJsonRead.Text(AItem, 'uri');
  Result.Line := TJsonRead.Int(AItem, 'line');
  Result.Text := Trim(TJsonRead.Text(AItem, 'text'));
  Result.Reason := TJsonRead.Text(AItem, 'reason');
  Result.Rule := TJsonRead.Text(AItem, 'rule');
end;

{ TAtlasTypeChangePlan }

class function TAtlasTypeChangePlan.FromJson(AValue: TJSONValue): TAtlasTypeChangePlan;
var
  mObject, mItem: TJSONObject;
begin
  Result := Default(TAtlasTypeChangePlan);
  mObject := TJsonRead.AsObject(AValue);
  if mObject = nil then
  begin
    Exit;
  end;
  Result.Name := TJsonRead.Text(mObject, 'name');
  Result.Kind := TJsonRead.Text(mObject, 'kind');
  Result.OldType := TJsonRead.Text(mObject, 'oldType');
  for mItem in TJsonRead.Objects(mObject, 'candidates') do
  begin
    Result.Candidates := Result.Candidates + [CandidateOf(mItem)];
  end;
  Result.Issues := IssuesOf(mObject);
end;

class function TAtlasTypeChangePlan.IssuesOf(AReply: TJSONObject): TArray<TAtlasTypeChangeIssue>;
var
  mItem: TJSONObject;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(AReply, 'issues') do
  begin
    Result := Result + [IssueOf(mItem)];
  end;
end;

function TAtlasTypeChangePlan.Choosable: TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(Candidates) do
  begin
    if Candidates[mIndex].Enabled then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

function TAtlasTypeChangePlan.IsNewType(const ANewType: string): Boolean;
var
  mNew: string;
begin
  mNew := Trim(ANewType);
  // Groß-/Kleinschreibung zählt in Delphi nicht; Leerraum in generischen Typen schon gar nicht.
  Result := (mNew <> '') and not SameText(StringReplace(mNew, ' ', '', [rfReplaceAll]),
    StringReplace(OldType, ' ', '', [rfReplaceAll]));
end;

function TAtlasTypeChangePlan.RequestJson(const ANewType: string; const AChosen: TArray<Boolean>): TJSONObject;
var
  mMembers: TJSONArray;
  mIndexes: TArray<Integer>;
  mPosition: Integer;
begin
  Result := TJSONObject.Create;
  Result.AddPair('newType', Trim(ANewType));
  mMembers := TJSONArray.Create;
  mIndexes := Choosable;
  for mPosition := 0 to High(mIndexes) do
  begin
    if (mPosition > High(AChosen)) or AChosen[mPosition] then
    begin
      mMembers.AddElement(TJSONNumber.Create(Candidates[mIndexes[mPosition]].Id));
    end;
  end;
  Result.AddPair('members', mMembers);
end;

end.
