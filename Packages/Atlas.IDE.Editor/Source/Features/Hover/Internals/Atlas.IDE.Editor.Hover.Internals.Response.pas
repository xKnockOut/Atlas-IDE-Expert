/// <summary>Antwort des Servers auf textDocument/hover als Inhalt des Tooltips lesen.</summary>
/// <remarks>
/// Liest das Objekt "atlas" der Antwort (#442, #588): Deklaration, Unit, Dokumentation (Klartext und strukturiert samt
/// Anzeige), Wert, Veraltung, Art und Herkunft, Fundort, Typnamen in der Deklaration als Links, Vererbungskette,
/// published-Mitglieder (#110, "published") und neu zugewiesene Variablen (#712, "reassigned"). Dazu die
/// Zusatzabschnitte "bindings" (#2566), "eventBindings" (#2592), "effects" (#3928), "raises" (#2598) und "members"
/// (#3076); ist ein Abschnitt auf dem Server abgeschaltet, fehlt sein Feld.
/// Ohne "atlas" (fremder Server, Direktiven, Schlüsselwörter) wird der Klartext in Deklaration und Doku geteilt.
/// </remarks>
unit Atlas.IDE.Editor.Hover.Internals.Response;

interface

uses
  System.JSON,
  Atlas.IDE.Editor.Hover.Contract;

type
  /// <summary>Hover-Antwort lesen.</summary>
  TAtlasHoverResponse = class
  public
    /// <summary>Inhalt aus der Hover-Antwort AHover; leer ohne.</summary>
    class function FromHover(const AHover: TJSONValue): TAtlasHoverData; static;
    /// <summary>Wie FromHover; gibt AResponse danach frei (Antwort von TLspSession.HoverResponseAt).</summary>
    class function FromResponse(AResponse: TJSONValue): TAtlasHoverData; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  System.Math,
  Atlas.Plugin.Documentation.Contract;

/// <summary>Typ mit Fundort aus AObject.</summary>
function TypeRefFromJson(const AObject: TJSONObject): TAtlasHoverTypeRef;
begin
  Result := Default(TAtlasHoverTypeRef);
  Result.Name := AObject.GetValue<string>('name', '');
  Result.UnitName := AObject.GetValue<string>('unit', '');
  Result.FileName := AObject.GetValue<string>('file', '');
  Result.Line := AObject.GetValue<Integer>('line', 0);
  Result.Character := AObject.GetValue<Integer>('character', 0);
end;

/// <summary>Klartext der Antwort: "contents" als Text oder mit "value"; '' ohne.</summary>
function PlainText(const AHover: TJSONValue): string;
var
  mContents: TJSONValue;
begin
  Result := '';
  if not (AHover is TJSONObject) then
  begin
    Exit;
  end;
  mContents := TJSONObject(AHover).GetValue('contents');
  if mContents is TJSONString then
  begin
    Result := mContents.Value;
  end
  else if mContents is TJSONObject then
  begin
    Result := TJSONObject(mContents).GetValue<string>('value', '');
  end;
end;

/// <summary>published-Mitglied aus AObject (#110).</summary>
function MemberFromJson(AObject: TJSONObject): TAtlasHoverMember;
var
  mKind: string;
begin
  Result := Default(TAtlasHoverMember);
  Result.Name := AObject.GetValue<string>('name', '');
  Result.TypeName := AObject.GetValue<string>('type', '');
  Result.DefaultValue := AObject.GetValue<string>('default', '');
  mKind := AObject.GetValue<string>('defaultKind', '');
  if mKind = 'explicit' then
  begin
    Result.DefaultKind := hdExplicit;
  end
  else if mKind = 'implicit' then
  begin
    Result.DefaultKind := hdImplicit;
  end
  else if mKind = 'nodefault' then
  begin
    Result.DefaultKind := hdNoDefault;
  end;
  Result.Stored := AObject.GetValue<string>('stored', '');
  Result.DeclaringClass := AObject.GetValue<string>('declaringClass', '');
  Result.IsEvent := AObject.GetValue<Boolean>('event', False);
end;

/// <summary>Rückfall ohne "atlas": erster Absatz Deklaration, der Rest Doku; Markdown-Zäune entfernen.</summary>
procedure ReadPlain(var AData: TAtlasHoverData; const AHover: TJSONValue);
var
  mText: string;
  mSplit: Integer;
begin
  mText := StringReplace(PlainText(AHover), '```pascal', '', [rfReplaceAll]);
  mText := Trim(StringReplace(mText, '```', '', [rfReplaceAll]));
  mSplit := Pos(#10#10, mText);
  if mSplit = 0 then
  begin
    AData.Declaration := mText;
  end
  else
  begin
    AData.Declaration := Trim(Copy(mText, 1, mSplit - 1));
    AData.Documentation := Trim(Copy(mText, mSplit + 2, MaxInt));
  end;
end;

/// <summary>Doku als Klartext und strukturiert (#654) samt Anzeige laut Server.</summary>
procedure ReadDocumentation(var AData: TAtlasHoverData; AAtlas: TJSONObject);
begin
  // "documentation" ist strukturiert (#654), der Klartext steht in "documentationText"; ältere Server schicken nur
  // Text.
  if not AAtlas.TryGetValue<string>('documentationText', AData.Documentation) and
    (AAtlas.GetValue('documentation') is TJSONString) then
  begin
    AData.Documentation := AAtlas.GetValue('documentation').Value;
  end;
  AData.Doc := TAtlasDoc.FromJson(AAtlas.GetValue('documentation'));
  // Nur Begründungen (#1123) bzw. der Inhalt einer Unit (#1921) strukturiert: die Doku als Klartext davor, sonst
  // fiele sie weg (beim Unit-Namen der Dateipfad).
  if (AData.Documentation <> '') and not AData.Doc.IsEmpty and
    (Length(AData.Doc.Sections) = Length(AData.Doc.SectionsOf(TAtlasDocSectionKind.Rationale)) +
    Length(AData.Doc.SectionsOf(TAtlasDocSectionKind.UnitContents))) then
  begin
    AData.Doc.Sections := TAtlasDoc.FromText(AData.Documentation).Sections + AData.Doc.Sections;
  end;
  AData.Display := TAtlasDocDisplay.FromJson(AAtlas.GetValue('xmlDoc'),
    TAtlasDocDisplay.Create(TAtlasDocExpand.Last, 0));
end;

/// <summary>Typnamen in der Deklaration als Verweise.</summary>
function LinksFromJson(AAtlas: TJSONObject): TArray<TAtlasHoverLink>;
var
  mList: TJSONArray;
  mValue: TJSONValue;
  mItem: TJSONObject;
  mLink: TAtlasHoverLink;
begin
  Result := nil;
  if not AAtlas.TryGetValue<TJSONArray>('links', mList) then
  begin
    Exit;
  end;
  for mValue in mList do
  begin
    if mValue is TJSONObject then
    begin
      mItem := TJSONObject(mValue);
      mLink.Start := mItem.GetValue<Integer>('start', 0);
      mLink.Length := mItem.GetValue<Integer>('length', 0);
      mLink.Target := TypeRefFromJson(mItem);
      if mLink.Length > 0 then
      begin
        Result := Result + [mLink];
      end;
    end;
  end;
end;

/// <summary>Vererbungskette.</summary>
function AncestorsFromJson(AAtlas: TJSONObject): TArray<TAtlasHoverTypeRef>;
var
  mList: TJSONArray;
  mValue: TJSONValue;
begin
  Result := nil;
  if not AAtlas.TryGetValue<TJSONArray>('ancestors', mList) then
  begin
    Exit;
  end;
  for mValue in mList do
  begin
    if mValue is TJSONObject then
    begin
      Result := Result + [TypeRefFromJson(TJSONObject(mValue))];
    end;
  end;
end;

/// <summary>published-Properties und Ereignisse (#110).</summary>
procedure ReadPublished(var AData: TAtlasHoverData; AAtlas: TJSONObject);
var
  mItem: TJSONObject;
  mList: TJSONArray;
  mValue: TJSONValue;
begin
  if not AAtlas.TryGetValue<TJSONObject>('published', mItem) then
  begin
    Exit;
  end;
  AData.DefaultProperty := mItem.GetValue<string>('defaultProperty', '');
  if not mItem.TryGetValue<TJSONArray>('members', mList) then
  begin
    Exit;
  end;
  for mValue in mList do
  begin
    if mValue is TJSONObject then
    begin
      AData.Members := AData.Members + [MemberFromJson(TJSONObject(mValue))];
    end;
  end;
end;

/// <summary>Neu zugewiesene Variablen (#712).</summary>
procedure ReadReassigned(var AData: TAtlasHoverData; AAtlas: TJSONObject);
var
  mItem: TJSONObject;
  mList: TJSONArray;
  mValue: TJSONValue;
begin
  if not AAtlas.TryGetValue<TJSONObject>('reassigned', mItem) then
  begin
    Exit;
  end;
  AData.ReassignedTarget := mItem.GetValue<string>('target', '');
  AData.ReassignedWrites := mItem.GetValue<Integer>('writes', 0);
  if not mItem.TryGetValue<TJSONArray>('lines', mList) then
  begin
    Exit;
  end;
  for mValue in mList do
  begin
    if mValue is TJSONNumber then
    begin
      AData.ReassignedLines := AData.ReassignedLines + [TJSONNumber(mValue).AsInt];
    end;
  end;
end;

/// <summary>Sprungziel aus file/line/character von AObject anhängen; Index in AJumps bzw. -1 ohne Datei.</summary>
function AddJump(var AJumps: TArray<TAtlasHoverTypeRef>; AObject: TJSONObject; const AName: string): Integer;
var
  mRef: TAtlasHoverTypeRef;
begin
  Result := -1;
  mRef := TypeRefFromJson(AObject);
  if not mRef.HasLocation then
  begin
    Exit;
  end;
  mRef.Name := AName;
  Result := Length(AJumps);
  SetLength(AJumps, Result + 1);
  AJumps[Result] := mRef;
end;

/// <summary>Eingesetzte Typargumente (#2566).</summary>
procedure ReadBindings(var AFacts: TAtlasHoverFacts; AAtlas: TJSONObject);
var
  mObject, mItem: TJSONObject;
  mList: TJSONArray;
  mValue: TJSONValue;
  mBinding: TAtlasHoverBinding;
begin
  if not AAtlas.TryGetValue<TJSONObject>('bindings', mObject) then
  begin
    Exit;
  end;
  AFacts.BindingsOrigin := mObject.GetValue<string>('origin', '');
  if not mObject.TryGetValue<TJSONArray>('items', mList) then
  begin
    Exit;
  end;
  for mValue in mList do
  begin
    if mValue is TJSONObject then
    begin
      mItem := TJSONObject(mValue);
      mBinding.Name := mItem.GetValue<string>('name', '');
      mBinding.TypeName := mItem.GetValue<string>('type', '');
      mBinding.Jump := AddJump(AFacts.Jumps, mItem, mBinding.TypeName);
      AFacts.Bindings := AFacts.Bindings + [mBinding];
    end;
  end;
end;

/// <summary>Verdrahtete Handler einer Ereignis-Eigenschaft (#2592).</summary>
procedure ReadEventBindings(var AFacts: TAtlasHoverFacts; AAtlas: TJSONObject);
var
  mObject, mItem: TJSONObject;
  mList: TJSONArray;
  mValue: TJSONValue;
  mBinding: TAtlasHoverEventBinding;
begin
  if not AAtlas.TryGetValue<TJSONObject>('eventBindings', mObject) then
  begin
    Exit;
  end;
  AFacts.Event := mObject.GetValue<string>('event', '');
  AFacts.EventsOmitted := mObject.GetValue<Integer>('omitted', 0);
  if not mObject.TryGetValue<TJSONArray>('items', mList) then
  begin
    Exit;
  end;
  for mValue in mList do
  begin
    if mValue is TJSONObject then
    begin
      mItem := TJSONObject(mValue);
      mBinding.FromForm := SameText(mItem.GetValue<string>('origin', ''), 'form');
      mBinding.Component := mItem.GetValue<string>('component', '');
      mBinding.Handler := mItem.GetValue<string>('handler', '');
      mBinding.Cleared := mItem.GetValue<Boolean>('cleared', False);
      mBinding.SourceFile := mItem.GetValue<string>('source', '');
      mBinding.SourceLine := mItem.GetValue<Integer>('sourceLine', 0);
      mBinding.Jump := AddJump(AFacts.Jumps, mItem, mBinding.Handler);
      AFacts.EventBindings := AFacts.EventBindings + [mBinding];
    end;
  end;
end;

/// <summary>Zeile „Wirkungen“ (#3928): Text des Servers und die Stelle sites[lead].</summary>
procedure ReadEffects(var AFacts: TAtlasHoverFacts; AAtlas: TJSONObject);
var
  mObject, mSite: TJSONObject;
  mList: TJSONArray;
  mLead: Integer;
begin
  AFacts.Effects.Jump := -1;
  if not AAtlas.TryGetValue<TJSONObject>('effects', mObject) then
  begin
    Exit;
  end;
  AFacts.Effects.Summary := mObject.GetValue<string>('summary', '');
  mLead := mObject.GetValue<Integer>('lead', 0);
  if not mObject.TryGetValue<TJSONArray>('sites', mList) or (mLead < 0) or (mLead >= mList.Count) or
    not (mList.Items[mLead] is TJSONObject) then
  begin
    Exit;
  end;
  mSite := TJSONObject(mList.Items[mLead]);
  AFacts.Effects.Jump := AddJump(AFacts.Jumps, mSite, mSite.GetValue<string>('call', ''));
  if AFacts.Effects.Jump >= 0 then
  begin
    AFacts.Effects.Place := AFacts.Jumps[AFacts.Effects.Jump].PlaceText;
  end;
end;

/// <summary>Ausnahme aus AItem; ihre Fundstelle kommt nach AJumps.</summary>
function RaiseFromJson(var AJumps: TArray<TAtlasHoverTypeRef>; AItem: TJSONObject): TAtlasHoverRaise;
var
  mOrigin: string;
  mPath: TJSONArray;
  mValue: TJSONValue;
begin
  Result := Default(TAtlasHoverRaise);
  Result.ExceptionClass := AItem.GetValue<string>('class', '');
  mOrigin := AItem.GetValue<string>('origin', '');
  if SameText(mOrigin, 'xmlDoc') then
  begin
    Result.Origin := TAtlasHoverRaiseOrigin.XmlDoc;
  end
  else if SameText(mOrigin, 'library') then
  begin
    Result.Origin := TAtlasHoverRaiseOrigin.Library_;
  end;
  if AItem.TryGetValue<TJSONArray>('path', mPath) then
  begin
    for mValue in mPath do
    begin
      Result.Path := Result.Path + [mValue.Value];
    end;
  end;
  Result.FileName := AItem.GetValue<string>('file', '');
  Result.Line := AItem.GetValue<Integer>('line', 0);
  Result.Jump := AddJump(AJumps, AItem, Result.ExceptionClass);
end;

/// <summary>„Kann auslösen“ (#2598).</summary>
procedure ReadRaises(var AFacts: TAtlasHoverFacts; AAtlas: TJSONObject);
var
  mObject: TJSONObject;
  mList: TJSONArray;
  mValue: TJSONValue;
begin
  if not AAtlas.TryGetValue<TJSONObject>('raises', mObject) then
  begin
    Exit;
  end;
  AFacts.RaisesDepth := Max(1, mObject.GetValue<Integer>('depth', 1));
  AFacts.VirtualCalls := mObject.GetValue<Integer>('virtualCalls', 0);
  AFacts.MethodPointers := mObject.GetValue<Integer>('methodPointers', 0);
  AFacts.Truncated := mObject.GetValue<Boolean>('truncated', False);
  if not mObject.TryGetValue<TJSONArray>('items', mList) then
  begin
    Exit;
  end;
  for mValue in mList do
  begin
    if mValue is TJSONObject then
    begin
      AFacts.Raises := AFacts.Raises + [RaiseFromJson(AFacts.Jumps, TJSONObject(mValue))];
    end;
  end;
end;

/// <summary>Mitglied aus AItem; seine Deklaration kommt nach AJumps.</summary>
function MemberRowFromJson(var AJumps: TArray<TAtlasHoverTypeRef>; AItem: TJSONObject): TAtlasHoverTypeMember;
var
  mList: TJSONArray;
  mValue: TJSONValue;
begin
  Result := Default(TAtlasHoverTypeMember);
  Result.Name := AItem.GetValue<string>('name', '');
  Result.Kind := AItem.GetValue<string>('kind', '');
  Result.Signature := AItem.GetValue<string>('signature', Result.Name);
  Result.TypeName := AItem.GetValue<string>('type', '');
  Result.IsClass := AItem.GetValue<Boolean>('class', False);
  Result.Access := AItem.GetValue<string>('access', '');
  Result.VariantBranch := AItem.GetValue<string>('variant', '');
  Result.DeclaringType := AItem.GetValue<string>('declaringType', '');
  if AItem.TryGetValue<TJSONArray>('directives', mList) then
  begin
    for mValue in mList do
    begin
      Result.Directives := Trim(Result.Directives + ' ' + mValue.Value);
    end;
  end;
  Result.Jump := AddJump(AJumps, AItem, Result.Name);
end;

/// <summary>Mitgliedertabelle (#3076).</summary>
procedure ReadTypeMembers(var AFacts: TAtlasHoverFacts; AAtlas: TJSONObject);
var
  mObject: TJSONObject;
  mList: TJSONArray;
  mValue: TJSONValue;
begin
  if not AAtlas.TryGetValue<TJSONObject>('members', mObject) then
  begin
    Exit;
  end;
  AFacts.TypeMembers.TypeName := mObject.GetValue<string>('type', '');
  AFacts.TypeMembers.Omitted := mObject.GetValue<Integer>('omitted', 0);
  if mObject.TryGetValue<TJSONArray>('interfaces', mList) then
  begin
    for mValue in mList do
    begin
      AFacts.TypeMembers.Interfaces := AFacts.TypeMembers.Interfaces + [mValue.Value];
    end;
  end;
  if not mObject.TryGetValue<TJSONArray>('members', mList) then
  begin
    Exit;
  end;
  for mValue in mList do
  begin
    if mValue is TJSONObject then
    begin
      AFacts.TypeMembers.Members := AFacts.TypeMembers.Members + [MemberRowFromJson(AFacts.Jumps,
        TJSONObject(mValue))];
    end;
  end;
end;

/// <summary>Zusatzabschnitte aus dem Objekt "atlas".</summary>
function FactsFromJson(AAtlas: TJSONObject): TAtlasHoverFacts;
begin
  Result := Default(TAtlasHoverFacts);
  ReadBindings(Result, AAtlas);
  ReadEventBindings(Result, AAtlas);
  ReadEffects(Result, AAtlas);
  ReadRaises(Result, AAtlas);
  ReadTypeMembers(Result, AAtlas);
end;

{ TAtlasHoverResponse }

class function TAtlasHoverResponse.FromResponse(AResponse: TJSONValue): TAtlasHoverData;
begin
  try
    Result := FromHover(AResponse);
  finally
    AResponse.Free;
  end;
end;

class function TAtlasHoverResponse.FromHover(const AHover: TJSONValue): TAtlasHoverData;
var
  mAtlas: TJSONObject;
begin
  Result := Default(TAtlasHoverData);
  mAtlas := nil;
  if AHover is TJSONObject then
  begin
    mAtlas := TJSONObject(AHover).GetValue('atlas') as TJSONObject;
  end;
  if mAtlas = nil then
  begin
    ReadPlain(Result, AHover);
    Exit;
  end;
  Result.Declaration := mAtlas.GetValue<string>('declaration', '');
  Result.UnitName := mAtlas.GetValue<string>('unit', '');
  ReadDocumentation(Result, mAtlas);
  Result.Value := mAtlas.GetValue<string>('value', '');
  Result.Deprecation := mAtlas.GetValue<string>('deprecation', '');
  Result.Kind := mAtlas.GetValue<string>('kind', '');
  Result.Origin := mAtlas.GetValue<string>('origin', '');
  Result.DocWiki := mAtlas.GetValue<string>('docWiki', '');
  Result.Location := TypeRefFromJson(mAtlas);
  Result.Location.Name := '';
  Result.Location.UnitName := Result.UnitName;
  Result.ChainOf := mAtlas.GetValue<string>('chainOf', '');
  Result.Links := LinksFromJson(mAtlas);
  Result.Ancestors := AncestorsFromJson(mAtlas);
  ReadPublished(Result, mAtlas);
  ReadReassigned(Result, mAtlas);
  Result.Facts := FactsFromJson(mAtlas);
  // Der angezeigte Typ selbst: erstes Kettenglied mit demselben Fundort.
  if (Length(Result.Ancestors) > 0) and Result.Ancestors[0].IsAt(Result.Location) then
  begin
    Result.Location.Name := Result.Ancestors[0].Name;
  end;
end;

end.
