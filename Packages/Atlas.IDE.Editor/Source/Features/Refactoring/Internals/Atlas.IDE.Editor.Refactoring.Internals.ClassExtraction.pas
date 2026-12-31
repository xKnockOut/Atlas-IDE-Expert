/// <summary>Eingabemaske „Mitglieder herauslösen“ ohne VCL, gemeinsam für Interface, Basisklasse, Klasse und
/// Verschieben.</summary>
/// <remarks>
/// Eingabemaske „Mitglieder herauslösen“ ohne VCL, gemeinsam für „Interface
/// herauslösen“ (#664) und „Basisklasse herauslösen“ (#713): die Kandidaten
/// aus der Antwort von prepare (mit Häkchen, gesperrten Einträgen samt Grund),
/// Name und Ziel-Unit des neuen Typs, die Prüfung vor dem Absenden und das
/// JSON für den Server ({name, unit, members, abstract}). Für die Basisklasse
/// kommen dazu: Methoden nur abstrakt nach oben (canAbstract/abstract), die
/// Abhängigkeiten der Mitglieder (needs) mit Prüfung und „Abhängigkeiten
/// mitnehmen“ und das voreingestellte Ziel (unit). Für „Mitglied verschieben“
/// (#675) statt Name und Unit die Ziele (targets: ein Vorfahr bzw. mehrere
/// Nachfahren), eine Wahl (option: andere Nachfahren überschreiben bzw.
/// abstrakt im Vorfahren lassen) und ob Abhängigkeiten Pflicht sind
/// (needsRequired); das JSON ist dann {members, abstract, targets, option}.
/// Für „Klasse herauslösen“ (#2151) kommen der Name des Felds (field),
/// „Aufrufer umschreiben“ (rewriteCallers) und der Hinweis je Mitglied (note)
/// dazu; ein angehaktes Feld hakt die Methoden und Properties an, die nur
/// Gewähltes benutzen (Vorauswahl wie beim Server).
/// Die Prüfung liefert die Art des Fehlers, den Text wählt die Oberfläche in
/// ihrer Sprache. Eine Vorauswahl (Mehrfachauswahl der Gliederung, #2578)
/// hakt genau die genannten Mitglieder an.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.ClassExtraction;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Editor.Refactoring.Contract.Extraction;

type
  TAtlasClassExtractionModel = class(TInterfacedObject, IAtlasClassExtractionModel)
  private
    FSource: TAtlasExtractionSource;
    FName: string;
    FTargetUnit: string;
    FMembers: TArray<TAtlasExtractionMember>;
    FTargets: TArray<TAtlasExtractionTarget>;
    FOption: Boolean;
    FField: TAtlasExtractionField;
    /// <inheritdoc/>
    function GetMember(AIndex: Integer): TAtlasExtractionMember;
    /// <inheritdoc/>
    function GetCount: Integer;
    /// <summary>Index des Kandidaten mit der Kennung AId; -1 ohne.</summary>
    function IndexOfId(AId: Integer): Integer;
    /// <inheritdoc/>
    function GetTarget(AIndex: Integer): TAtlasExtractionTarget;
    /// <inheritdoc/>
    function GetTargetCount: Integer;
    /// <inheritdoc/>
    function GetSource: TAtlasExtractionSource;
    /// <inheritdoc/>
    function GetName: string;
    /// <inheritdoc/>
    procedure SetName(const AValue: string);
    /// <inheritdoc/>
    function GetTargetUnit: string;
    /// <inheritdoc/>
    procedure SetTargetUnit(const AValue: string);
    /// <inheritdoc/>
    function GetOption: Boolean;
    /// <inheritdoc/>
    procedure SetOption(AValue: Boolean);
    /// <inheritdoc/>
    function GetField: TAtlasExtractionField;
    /// <inheritdoc/>
    procedure SetField(const AValue: TAtlasExtractionField);
  public
    /// <summary>Aus der Antwort von prepare ({className, ownUnit, name, candidates, notes, units}).</summary>
    constructor Create(const APrepared: TJSONObject);
    /// <inheritdoc/>
    procedure SetChecked(AIndex: Integer; AChecked: Boolean);
    /// <inheritdoc/>
    procedure CheckAll(AChecked: Boolean);
    /// <summary>Zahl der angehakten Kandidaten.</summary>
    function CheckedCount: Integer;
    /// <summary>Hakt genau die wählbaren Mitglieder mit einem der Namen ANames an (Groß-/Kleinschreibung egal);
    /// ohne Namen bleibt die Auswahl des Servers.</summary>
    procedure Preselect(const ANames: TArray<string>);
    /// <summary>Methode nur abstrakt nach oben bzw. ganz verschieben; ohne Wirkung, wenn sie nicht abstrakt sein
    /// darf.</summary>
    procedure SetAbstract(AIndex: Integer; AAbstract: Boolean);
    /// <inheritdoc/>
    function HasModes: Boolean;
    /// <inheritdoc/>
    function HasNeeds: Boolean;
    /// <inheritdoc/>
    function MissingDependency(out AMember, ANeeded: string): Boolean;
    /// <summary>Hakt alles an, was die gewählten, ganz wandernden Mitglieder benutzen (auch über mehrere
    /// Stufen); liefert die Zahl neu angehakter Einträge.</summary>
    function TakeDependencies: Integer;
    /// <summary>Erster Fehler (Name, gleicher Name wie die Klasse, kein Mitglied, Unit-Name, fehlende
    /// Abhängigkeit); ASubject: betroffener Name (bei der Abhängigkeit das benutzende Mitglied).</summary>
    function Validate(out ASubject: string): TAtlasExtractionProblem; overload;
    /// <inheritdoc/>
    function Validate: TAtlasExtractionProblem; overload;
    /// <summary>Argument für den Server: {name, unit, members} und abstract mit den nur abstrakt wandernden
    /// Methoden, wenn es welche gibt; unit '' = dieselbe Unit. Mit Source.WithField dazu field und
    /// rewriteCallers. Der Aufrufer übernimmt das Objekt.</summary>
    function RequestJson: TJSONObject;
    /// <summary>Ziel-Unit für den Server; '' = die Unit der Klasse (auch wenn ihr Name eingetragen ist).</summary>
    function Target: string;
    /// <inheritdoc/>
    function IsMove: Boolean;
    /// <inheritdoc/>
    procedure SetTargetChecked(AIndex: Integer; AChecked: Boolean);
    /// <summary>Namen der gewählten Ziele.</summary>
    function CheckedTargets: TArray<string>;
  end;

implementation

uses
  System.Generics.Collections,
  System.StrUtils,
  Atlas.Text.Names,
  Atlas.Text.Json;

function IsName(const AName: string): Boolean;
begin
  Result := IsValidIdent(AName) and not TTextNames.IsReservedWord(AName);
end;

/// <summary>Unit-Name mit Punkten, jeder Teil ein Bezeichner.</summary>
function IsUnitName(const AName: string): Boolean;
var
  mPart: string;
begin
  Result := AName <> '';
  for mPart in AName.Split(['.']) do
  begin
    if not IsValidIdent(mPart) then
    begin
      Exit(False);
    end;
  end;
end;

function StringOf(AObject: TJSONObject; const AKey: string): string;
var
  mValue: TJSONValue;
begin
  Result := '';
  if AObject = nil then
  begin
    Exit;
  end;
  mValue := AObject.GetValue(AKey);
  if (mValue <> nil) and not (mValue is TJSONNull) then
  begin
    Result := mValue.Value;
  end;
end;

{ TAtlasClassExtractionModel }

/// <summary>Option aus prepare ({kind, value}); nil, wenn keine angeboten wird.</summary>
function OptionOf(APrepared: TJSONObject): TJSONObject;
begin
  Result := nil;
  if (APrepared <> nil) and (APrepared.GetValue('option') is TJSONObject) then
  begin
    Result := TJSONObject(APrepared.GetValue('option'));
  end;
end;

function ReadSource(APrepared: TJSONObject): TAtlasExtractionSource;
begin
  Result := Default(TAtlasExtractionSource);
  Result.SourceClass := StringOf(APrepared, 'className');
  Result.OwnUnit := StringOf(APrepared, 'ownUnit');
  Result.Notes := TJsonRead.Strings(APrepared, 'notes');
  Result.Units := TJsonRead.Strings(APrepared, 'units');
  Result.MemberName := StringOf(APrepared, 'member');
  Result.Direction := StringOf(APrepared, 'direction');
  Result.NeedsRequired := TJsonRead.FlagOr(APrepared, 'needsRequired', True);
  Result.MultiTarget := TJsonRead.FlagOr(APrepared, 'multiTarget', False);
  Result.OptionKind := StringOf(OptionOf(APrepared), 'kind');
  Result.WithField := (APrepared <> nil) and (APrepared.GetValue('field') <> nil);
end;

/// <summary>Einträge der Liste AKey, die Objekte sind.</summary>
function ObjectsOf(APrepared: TJSONObject; const AKey: string): TArray<TJSONObject>;
var
  mItem: TJSONValue;
begin
  Result := nil;
  if (APrepared <> nil) and (APrepared.GetValue(AKey) is TJSONArray) then
  begin
    for mItem in TJSONArray(APrepared.GetValue(AKey)) do
    begin
      if mItem is TJSONObject then
      begin
        Result := Result + [TJSONObject(mItem)];
      end;
    end;
  end;
end;

function ReadTargets(APrepared: TJSONObject): TArray<TAtlasExtractionTarget>;
var
  mEntry: TJSONObject;
  mTarget: TAtlasExtractionTarget;
begin
  Result := nil;
  for mEntry in ObjectsOf(APrepared, 'targets') do
  begin
    mTarget := Default(TAtlasExtractionTarget);
    mTarget.Name := StringOf(mEntry, 'name');
    mTarget.UnitName := StringOf(mEntry, 'unit');
    mTarget.Checked := TJsonRead.FlagOr(mEntry, 'checked', False);
    Result := Result + [mTarget];
  end;
end;

function ReadMember(AEntry: TJSONObject): TAtlasExtractionMember;
begin
  Result := Default(TAtlasExtractionMember);
  if AEntry.GetValue('id') is TJSONNumber then
  begin
    Result.Id := TJSONNumber(AEntry.GetValue('id')).AsInt;
  end;
  Result.Name := StringOf(AEntry, 'name');
  Result.Kind := StringOf(AEntry, 'kind');
  Result.Display := StringOf(AEntry, 'display');
  Result.Visibility := StringOf(AEntry, 'visibility');
  Result.Enabled := TJsonRead.FlagOr(AEntry, 'enabled', True);
  Result.Checked := TJsonRead.FlagOr(AEntry, 'checked', False) and Result.Enabled;
  Result.Reason := StringOf(AEntry, 'reason');
  Result.CanAbstract := TJsonRead.FlagOr(AEntry, 'canAbstract', False) and Result.Enabled;
  Result.Abstract := TJsonRead.FlagOr(AEntry, 'abstract', False) and Result.CanAbstract;
  Result.Needs := TJsonRead.Ints(AEntry, 'needs');
  Result.Note := StringOf(AEntry, 'note');
end;

function ReadMembers(APrepared: TJSONObject): TArray<TAtlasExtractionMember>;
var
  mEntry: TJSONObject;
begin
  Result := nil;
  for mEntry in ObjectsOf(APrepared, 'candidates') do
  begin
    Result := Result + [ReadMember(mEntry)];
  end;
end;

/// <summary>Stelle des Mitglieds mit der Kennung AId; -1 ohne.</summary>
function IndexIn(const AMembers: TArray<TAtlasExtractionMember>; AId: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := High(AMembers) downto 0 do
  begin
    if AMembers[mIndex].Id = AId then
    begin
      Result := mIndex;
    end;
  end;
end;

/// <summary>Hakt an, was AMembers[AIndex] benutzt und noch fehlt; liefert die Zahl neu angehakter Einträge.
/// </summary>
function TakeNeedsOf(var AMembers: TArray<TAtlasExtractionMember>; AIndex: Integer): Integer;
var
  mNeed, mNeeded: Integer;
begin
  Result := 0;
  for mNeed in AMembers[AIndex].Needs do
  begin
    mNeeded := IndexIn(AMembers, mNeed);
    if (mNeeded >= 0) and AMembers[mNeeded].Enabled and not AMembers[mNeeded].Checked then
    begin
      AMembers[mNeeded].Checked := True;
      Inc(Result);
    end;
  end;
end;

{ TAtlasClassExtractionModel }

constructor TAtlasClassExtractionModel.Create(const APrepared: TJSONObject);
begin
  inherited Create;
  FSource := ReadSource(APrepared);
  FName := StringOf(APrepared, 'name');
  FTargetUnit := StringOf(APrepared, 'unit');
  FOption := TJsonRead.FlagOr(OptionOf(APrepared), 'value', False);
  FField.Name := StringOf(APrepared, 'field');
  FField.RewriteCallers := False;
  FTargets := ReadTargets(APrepared);
  FMembers := ReadMembers(APrepared);
end;

function TAtlasClassExtractionModel.GetSource: TAtlasExtractionSource;
begin
  Result := FSource;
end;

function TAtlasClassExtractionModel.GetName: string;
begin
  Result := FName;
end;

procedure TAtlasClassExtractionModel.SetName(const AValue: string);
begin
  FName := AValue;
end;

function TAtlasClassExtractionModel.GetTargetUnit: string;
begin
  Result := FTargetUnit;
end;

procedure TAtlasClassExtractionModel.SetTargetUnit(const AValue: string);
begin
  FTargetUnit := AValue;
end;

function TAtlasClassExtractionModel.GetOption: Boolean;
begin
  Result := FOption;
end;

procedure TAtlasClassExtractionModel.SetOption(AValue: Boolean);
begin
  FOption := AValue;
end;

function TAtlasClassExtractionModel.GetField: TAtlasExtractionField;
begin
  Result := FField;
end;

procedure TAtlasClassExtractionModel.SetField(const AValue: TAtlasExtractionField);
begin
  FField := AValue;
end;

function TAtlasClassExtractionModel.GetMember(AIndex: Integer): TAtlasExtractionMember;
begin
  Result := FMembers[AIndex];
end;

function TAtlasClassExtractionModel.GetCount: Integer;
begin
  Result := Length(FMembers);
end;

function TAtlasClassExtractionModel.GetTarget(AIndex: Integer): TAtlasExtractionTarget;
begin
  Result := FTargets[AIndex];
end;

function TAtlasClassExtractionModel.GetTargetCount: Integer;
begin
  Result := Length(FTargets);
end;

function TAtlasClassExtractionModel.IndexOfId(AId: Integer): Integer;
begin
  Result := IndexIn(FMembers, AId);
end;

/// <summary>Benutzt AMember nur angehakte Mitglieder (und mindestens eins)?</summary>
function UsesOnlyChecked(const AMembers: TArray<TAtlasExtractionMember>; const AMember: TAtlasExtractionMember):
  Boolean;
var
  mNeed, mIndex: Integer;
begin
  Result := AMember.Needs <> nil;
  for mNeed in AMember.Needs do
  begin
    mIndex := IndexIn(AMembers, mNeed);
    if (mIndex < 0) or not AMembers[mIndex].Checked then
    begin
      Exit(False);
    end;
  end;
end;

/// <summary>Hakt wählbare Methoden und Properties an, deren Abhängigkeiten alle angehakt sind (#2151).</summary>
procedure CheckUsers(var AMembers: TArray<TAtlasExtractionMember>);
var
  mIndex: Integer;
  mChanged: Boolean;
begin
  // Über mehrere Stufen: Eine Property über einen Getter, der nur gewählte Felder liest.
  repeat
    mChanged := False;
    for mIndex := 0 to High(AMembers) do
    begin
      if AMembers[mIndex].Enabled and not AMembers[mIndex].Checked and (AMembers[mIndex].Kind <> 'field') and
        UsesOnlyChecked(AMembers, AMembers[mIndex]) then
      begin
        AMembers[mIndex].Checked := True;
        mChanged := True;
      end;
    end;
  until not mChanged;
end;

procedure TAtlasClassExtractionModel.SetChecked(AIndex: Integer; AChecked: Boolean);
begin
  if (AIndex < 0) or (AIndex > High(FMembers)) or not FMembers[AIndex].Enabled then
  begin
    Exit;
  end;
  FMembers[AIndex].Checked := AChecked;
  if AChecked and FSource.WithField and (FMembers[AIndex].Kind = 'field') then
  begin
    CheckUsers(FMembers);
  end;
end;


procedure TAtlasClassExtractionModel.CheckAll(AChecked: Boolean);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FMembers) do
  begin
    SetChecked(mIndex, AChecked);
  end;
end;

procedure TAtlasClassExtractionModel.Preselect(const ANames: TArray<string>);
var
  mIndex: Integer;
begin
  if ANames = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FMembers) do
  begin
    SetChecked(mIndex, IndexText(FMembers[mIndex].Name, ANames) >= 0);
  end;
end;

function TAtlasClassExtractionModel.CheckedCount: Integer;
var
  mMember: TAtlasExtractionMember;
begin
  Result := 0;
  for mMember in FMembers do
  begin
    if mMember.Checked then
    begin
      Inc(Result);
    end;
  end;
end;

procedure TAtlasClassExtractionModel.SetAbstract(AIndex: Integer; AAbstract: Boolean);
begin
  if (AIndex < 0) or (AIndex > High(FMembers)) or not FMembers[AIndex].CanAbstract then
  begin
    Exit;
  end;
  FMembers[AIndex].Abstract := AAbstract;
end;

function TAtlasClassExtractionModel.HasModes: Boolean;
var
  mMember: TAtlasExtractionMember;
begin
  Result := False;
  for mMember in FMembers do
  begin
    if mMember.CanAbstract then
    begin
      Exit(True);
    end;
  end;
end;

function TAtlasClassExtractionModel.HasNeeds: Boolean;
var
  mMember: TAtlasExtractionMember;
begin
  Result := False;
  for mMember in FMembers do
  begin
    if mMember.Needs <> nil then
    begin
      Exit(True);
    end;
  end;
end;

function TAtlasClassExtractionModel.MissingDependency(out AMember, ANeeded: string): Boolean;
var
  mMember: TAtlasExtractionMember;
  mNeed, mIndex: Integer;
begin
  AMember := '';
  ANeeded := '';
  // Eine abstrakte Methode nimmt ihren Rumpf nicht mit und braucht oben nichts.
  for mMember in FMembers do
  begin
    if mMember.Checked and not mMember.Abstract then
    begin
      for mNeed in mMember.Needs do
      begin
        mIndex := IndexOfId(mNeed);
        if (mIndex >= 0) and not FMembers[mIndex].Checked then
        begin
          AMember := mMember.Name;
          ANeeded := FMembers[mIndex].Name;
          Exit(True);
        end;
      end;
    end;
  end;
  Result := False;
end;

function TAtlasClassExtractionModel.TakeDependencies: Integer;
var
  mIndex, mTaken: Integer;
begin
  Result := 0;
  repeat
    mTaken := 0;
    for mIndex := 0 to High(FMembers) do
    begin
      if FMembers[mIndex].Checked and not FMembers[mIndex].Abstract then
      begin
        Inc(mTaken, TakeNeedsOf(FMembers, mIndex));
      end;
    end;
    Inc(Result, mTaken);
  until mTaken = 0;
end;

/// <summary>Fehler bei Name und Feld (nicht beim Verschieben); ASubject: betroffener Name.</summary>
function NameProblem(AIsMove: Boolean; const ASource: TAtlasExtractionSource; const AName, AField: string;
  out ASubject: string): TAtlasExtractionProblem;
begin
  Result := TAtlasExtractionProblem.None;
  ASubject := Trim(AName);
  if AIsMove then
  begin
    ASubject := '';
  end
  else if not IsName(ASubject) then
  begin
    Result := TAtlasExtractionProblem.BadName;
  end
  else if SameText(ASubject, ASource.SourceClass) then
  begin
    Result := TAtlasExtractionProblem.SameName;
  end
  else if ASource.WithField and not IsName(Trim(AField)) then
  begin
    ASubject := Trim(AField);
    Result := TAtlasExtractionProblem.BadField;
  end;
end;

function TAtlasClassExtractionModel.Validate(out ASubject: string): TAtlasExtractionProblem;
var
  mCandidate, mMember, mNeeded: string;
begin
  Result := NameProblem(IsMove, FSource, FName, FField.Name, ASubject);
  if Result <> TAtlasExtractionProblem.None then
  begin
    Exit;
  end;
  ASubject := '';
  if CheckedCount = 0 then
  begin
    Result := TAtlasExtractionProblem.NoMembers;
  end
  else if FSource.NeedsRequired and MissingDependency(mMember, mNeeded) then
  begin
    ASubject := mMember;
    Result := TAtlasExtractionProblem.MissingDependency;
  end
  else if IsMove then
  begin
    if CheckedTargets = nil then
    begin
      Result := TAtlasExtractionProblem.NoTarget;
    end;
  end
  else
  begin
    mCandidate := Target;
    if (mCandidate <> '') and not IsUnitName(mCandidate) then
    begin
      ASubject := mCandidate;
      Result := TAtlasExtractionProblem.BadUnit;
    end;
  end;
end;

function TAtlasClassExtractionModel.Validate: TAtlasExtractionProblem;
var
  mSubject: string;
begin
  Result := Validate(mSubject);
end;

/// <summary>Kennungen der angehakten Mitglieder; mit AOnlyAbstract nur der abstrakt wandernden, dann nil ohne
/// solche. Der Aufrufer übernimmt das Array.</summary>
function IdsOf(const AMembers: TArray<TAtlasExtractionMember>; AOnlyAbstract: Boolean): TJSONArray;
var
  mMember: TAtlasExtractionMember;
begin
  Result := nil;
  if not AOnlyAbstract then
  begin
    Result := TJSONArray.Create;
  end;
  for mMember in AMembers do
  begin
    if mMember.Checked and (mMember.Abstract or not AOnlyAbstract) then
    begin
      if Result = nil then
      begin
        Result := TJSONArray.Create;
      end;
      Result.AddElement(TJSONNumber.Create(mMember.Id));
    end;
  end;
end;

function TAtlasClassExtractionModel.RequestJson: TJSONObject;
var
  mList: TJSONArray;
  mName: string;
begin
  Result := TJSONObject.Create;
  if not IsMove then
  begin
    Result.AddPair('name', Trim(FName));
    Result.AddPair('unit', Target);
  end;
  if FSource.WithField then
  begin
    Result.AddPair('field', Trim(FField.Name));
    Result.AddPair('rewriteCallers', TJSONBool.Create(FField.RewriteCallers));
  end;
  Result.AddPair('members', IdsOf(FMembers, False));
  mList := IdsOf(FMembers, True);
  if mList <> nil then
  begin
    Result.AddPair('abstract', mList);
  end;
  if not IsMove then
  begin
    Exit;
  end;
  mList := TJSONArray.Create;
  for mName in CheckedTargets do
  begin
    mList.Add(mName);
  end;
  Result.AddPair('targets', mList);
  if FSource.OptionKind <> '' then
  begin
    Result.AddPair('option', TJSONBool.Create(FOption));
  end;
end;

function TAtlasClassExtractionModel.Target: string;
begin
  Result := Trim(FTargetUnit);
  if SameText(Result, FSource.OwnUnit) then
  begin
    Result := '';
  end;
end;

function TAtlasClassExtractionModel.IsMove: Boolean;
begin
  Result := FTargets <> nil;
end;

procedure TAtlasClassExtractionModel.SetTargetChecked(AIndex: Integer; AChecked: Boolean);
var
  mIndex: Integer;
begin
  if (AIndex < 0) or (AIndex > High(FTargets)) then
  begin
    Exit;
  end;
  if not FSource.MultiTarget then
  begin
    // Ein Vorfahr: genau einer gewählt.
    for mIndex := 0 to High(FTargets) do
    begin
      FTargets[mIndex].Checked := mIndex = AIndex;
    end;
    Exit;
  end;
  FTargets[AIndex].Checked := AChecked;
end;

function TAtlasClassExtractionModel.CheckedTargets: TArray<string>;
var
  mItem: TAtlasExtractionTarget;
begin
  Result := nil;
  for mItem in FTargets do
  begin
    if mItem.Checked then
    begin
      Result := Result + [mItem.Name];
    end;
  end;
end;

end.
