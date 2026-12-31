/// <summary>„Klasse herauslösen“: Klasse und Auswahl prüfen – Namen, Abhängigkeiten, Erzeugen und Freigeben.</summary>
/// <remarks>
/// „Klasse herauslösen“ (#2151): Klasse und Auswahl prüfen – Namen, Abhängigkeiten, Erzeugen und
/// Freigeben (#3096: aus Editing.Internals.ExtractClass gelöst). Den Text baut
/// Editing.Internals.ExtractClass.Builder.</remarks>
unit Editing.Internals.ExtractClass.Checks;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.ClassLayout,
  Editing.Internals.ExtractInterface,
  Editing.Internals.ExtractClass.Types;

type
  TStatementRef = record
    Member: Integer;
    Node: TSyntaxNode;
  end;

  /// <summary>Arbeitsstand von „Klasse herauslösen“ und die Prüfungen; Grundlage von TClassExtractionBuilder.
  /// </summary>
  TClassExtractionChecks = class
  protected
    FLayout: TClassLayout;
    FRequest: TExtractClassRequest;
    FName: string;
    FField: string;
    /// <summary>Property auf das neue Feld mit RewriteCallers; '' sonst.</summary>
    FAccessor: string;
    FBreak: string;
    FChosen: TArray<Integer>;
    FForwarded: TArray<Integer>;
    /// <summary>Gewählte Mitglieder, auf die die alte Klasse weiter zugreift.</summary>
    FAccessed: TArray<Integer>;
    /// <summary>Properties mit Feldzugriff, die Get/Set-Weiterleitungen bekommen.</summary>
    FAccessorProperties: TArray<Integer>;
    /// <summary>Freigaben gewählter Felder im Destruktor; sie wandern in den der neuen Klasse.</summary>
    FFrees: TArray<TStatementRef>;
    /// <summary>Zeilen vor dem Kopf der neuen Klasse (Vorwärtsdeklaration).</summary>
    FLeadLines: Integer;
    /// <summary>Gewählte Mitglieder, die wandern (ohne die, die als Weiterleitung bleiben).</summary>
    function Moving: TArray<Integer>;
    /// <summary>True, wenn AName ein gewähltes Mitglied ist; mit AOnlyMoving nur ein wanderndes.</summary>
    function IsChosenName(const AName: string; AOnlyMoving: Boolean): Boolean;
    /// <summary>Index des ersten Mitglieds mit dem Namen AName; -1 ohne.</summary>
    function MemberOfName(const AName: string): Integer;
    /// <summary>Stelle im Konstruktorblock ABlock für das Erzeugen: hinter inherited, sonst am Anfang; False, wenn sie
    /// sich nicht bestimmen lässt.</summary>
    function CreationIndex(AMember: Integer; ABlock: TSyntaxNode; out AIndex: Integer): Boolean;
    /// <summary>True, wenn ANode in einer Freigabe eines gewählten Felds liegt.</summary>
    function IsFreed(ANode: TSyntaxNode): Boolean;
    /// <summary>True, wenn die Klasse einen Konstruktor mit Rumpf hat.</summary>
    function HasConstructor: Boolean;
    /// <summary>True, wenn die Klasse von etwas anderem als TObject erbt; das Erzeugen gehört dann nach
    /// AfterConstruction.</summary>
    function NeedsAfterConstruction: Boolean;
  strict private
    /// <summary>True, wenn das Mitglied AId außerhalb der Klasse zu sehen ist und als Weiterleitung bleiben
    /// muss.</summary>
    function IsSeenOutside(AId: Integer): Boolean;
    /// <summary>Lässt die Zugriffsmethode AName der Property AProperty als Weiterleitung stehen; ein Feld bekommt
    /// Get/Set.</summary>
    procedure ForwardAccessor(AProperty: Integer; const AName: string);
    /// <summary>Bestimmt, welche gewählten Mitglieder als Weiterleitung in der alten Klasse bleiben.</summary>
    procedure ChooseForwards;
    /// <summary>Prüft Klassen- und Feldnamen auf Bezeichner und Kollisionen über ANameInUse; Grund oder ''.</summary>
    function CheckNames(const ANameInUse: TNameInUse): string;
    /// <summary>Prüft den Namen der Zugriffs-Property; Grund oder ''.</summary>
    function CheckAccessor: string;
    /// <summary>Prüft, dass etwas gewählt ist und alles Gewählte wählbar ist; Grund oder ''.</summary>
    function CheckChoice(const ACandidates: TArray<TExtractClassCandidate>): string;
    /// <summary>Prüft, dass Wanderndes nur Gewähltes benutzt, weil die neue Klasse die alte nicht kennt; Grund oder
    /// ''.</summary>
    function CheckNeeds: string;
    /// <summary>Prüft, ob Wanderndes von außen erreichbar bleibt; Grund oder ''.</summary>
    function CheckOutside: string;
    /// <summary>Prüft, dass bleibende Properties nicht auf wandernde Mitglieder ohne Weiterleitung zeigen; Grund oder
    /// ''.</summary>
    function CheckRemainingProperties: string;
    /// <summary>True, wenn ANode ein gewähltes Mitglied benutzt; dessen Name in AName.</summary>
    function UsesChosen(ANode: TSyntaxNode; out AName: string): Boolean;
    /// <summary>Prüft, ob sich das Erzeugen gewählter Felder in den Konstruktoren verschieben lässt; Grund oder
    /// ''.</summary>
    function CheckConstruction: string;
    /// <summary>True, wenn AStatement ein gewähltes Feld freigibt (Free bzw. FreeAndNil); Feldname in AName.</summary>
    function IsFree(AStatement: TSyntaxNode; out AName: string): Boolean;
    /// <summary>Sammelt die Freigaben gewählter Felder in den Destruktoren.</summary>
    procedure CollectFrees;
    /// <summary>Prüft, dass nach der Freigabe vor inherited nichts mehr Gewähltes benutzt; Grund oder ''.</summary>
    function CheckDestruction: string;
  public
    /// <summary>Prüfung für die Klasse ALayout (gehört dem Aufrufer) und die Anfrage ARequest; Namen werden
    /// getrimmt.</summary>
    constructor Create(ALayout: TClassLayout; const ARequest: TExtractClassRequest);
    /// <summary>Alle Prüfungen der Reihe nach; erster Grund oder '', wenn sich die Klasse herauslösen lässt.</summary>
    function Check(const ACandidates: TArray<TExtractClassCandidate>; const ANameInUse: TNameInUse): string;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.MemberTransfer,
  Editing.Internals.ExtractClass.Shared;

constructor TClassExtractionChecks.Create(ALayout: TClassLayout; const ARequest: TExtractClassRequest);
var
  mId: Integer;
begin
  inherited Create;
  FLayout := ALayout;
  FRequest := ARequest;
  FName := Trim(ARequest.Name);
  FField := Trim(ARequest.Field);
  FAccessor := '';
  if ARequest.RewriteCallers then
  begin
    FAccessor := Trim(ARequest.Accessor);
    if FAccessor = '' then
    begin
      FAccessor := AccessorName(FField);
    end;
  end;
  FBreak := ALayout.LineBreak;
  FChosen := nil;
  for mId in ARequest.Members do
  begin
    if not Has(FChosen, mId) then
    begin
      FChosen := FChosen + [mId];
    end;
  end;
end;

function TClassExtractionChecks.Moving: TArray<Integer>;
var
  mId: Integer;
begin
  Result := nil;
  for mId in FChosen do
  begin
    if not Has(FForwarded, mId) then
    begin
      Result := Result + [mId];
    end;
  end;
end;

function TClassExtractionChecks.IsChosenName(const AName: string; AOnlyMoving: Boolean): Boolean;
var
  mId: Integer;
begin
  for mId in FChosen do
  begin
    if SameText(FLayout.Members[mId].Name, AName) and not (AOnlyMoving and Has(FForwarded, mId)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TClassExtractionChecks.MemberOfName(const AName: string): Integer;
var
  mFound: TArray<Integer>;
begin
  mFound := FLayout.Find(AName);
  Result := -1;
  if mFound <> nil then
  begin
    Result := mFound[0];
  end;
end;

function TClassExtractionChecks.IsSeenOutside(AId: Integer): Boolean;
begin
  // Mit RewriteCallers schreibt das Protokoll die Aufrufer um; nur Mitglieder in Keep bleiben Weiterleitungen.
  Result := SeenFromOutside(FLayout, AId) and (not FRequest.RewriteCallers or
    MatchText(FLayout.Members[AId].Name, FRequest.Keep));
end;

procedure TClassExtractionChecks.ForwardAccessor(AProperty: Integer; const AName: string);
var
  mAccessor: Integer;
begin
  // Eine Zugriffsmethode bleibt als Weiterleitung, ein Feld bekommt Get/Set.
  mAccessor := MemberOfName(AName);
  if mAccessor < 0 then
  begin
    Exit;
  end;
  if FLayout.Members[mAccessor].Kind = TClassMemberKind.Method then
  begin
    if not Has(FForwarded, mAccessor) then
    begin
      FForwarded := FForwarded + [mAccessor];
    end;
  end
  else if not Has(FAccessorProperties, AProperty) then
  begin
    FAccessorProperties := FAccessorProperties + [AProperty];
  end;
end;

procedure TClassExtractionChecks.ChooseForwards;
var
  mId: Integer;
begin
  // Was außerhalb der Klasse zu sehen ist oder in der Unit über „.Name“ benutzt wird, bleibt als Weiterleitung.
  FForwarded := nil;
  FAccessorProperties := nil;
  for mId in FChosen do
  begin
    if IsSeenOutside(mId) then
    begin
      FForwarded := FForwarded + [mId];
    end;
  end;
  for mId in Copy(FForwarded) do
  begin
    if FLayout.Members[mId].Kind = TClassMemberKind.Property_ then
    begin
      ForwardAccessor(mId, FLayout.Members[mId].ReadAccessor);
      ForwardAccessor(mId, FLayout.Members[mId].WriteAccessor);
    end;
  end;
end;

function TClassExtractionChecks.CheckNames(const ANameInUse: TNameInUse): string;
begin
  Result := '';
  if not IsIdentifier(FName) then
  begin
    Result := cTexts[TEditingExtractClassText.BadIdentifier].Fmt([FName]);
  end
  else if not IsIdentifier(FField) then
  begin
    Result := cTexts[TEditingExtractClassText.BadIdentifier].Fmt([FField]);
  end
  else if SameText(FName, FLayout.Name) then
  begin
    Result := cTexts[TEditingExtractClassText.SameAsClass].Text;
  end
  else if Assigned(ANameInUse) and ANameInUse(FName) then
  begin
    Result := cTexts[TEditingExtractClassText.NameTaken].Fmt([FName]);
  end
  else if FLayout.Find(FField) <> nil then
  begin
    Result := cTexts[TEditingExtractClassText.FieldTaken].Fmt([FLayout.Name, FField]);
  end
  else if FRequest.RewriteCallers then
  begin
    Result := CheckAccessor;
  end;
end;

function TClassExtractionChecks.CheckAccessor: string;
begin
  Result := '';
  if not IsIdentifier(FAccessor) then
  begin
    Result := cTexts[TEditingExtractClassText.BadIdentifier].Fmt([FAccessor]);
  end
  else if SameText(FAccessor, FField) or (FLayout.Find(FAccessor) <> nil) then
  begin
    Result := cTexts[TEditingExtractClassText.FieldTaken].Fmt([FLayout.Name, FAccessor]);
  end;
end;

function TClassExtractionChecks.CheckChoice(const ACandidates: TArray<TExtractClassCandidate>): string;
var
  mId: Integer;
  mItem: TExtractClassCandidate;
  mFound: Boolean;
begin
  if FChosen = nil then
  begin
    Exit(cTexts[TEditingExtractClassText.SelectOne].Text);
  end;
  for mId in FChosen do
  begin
    mFound := False;
    for mItem in ACandidates do
    begin
      if mItem.Item.Id = mId then
      begin
        mFound := True;
        if not mItem.Item.Enabled then
        begin
          Exit(cTexts[TEditingExtractClassText.CannotMove].Fmt([mItem.Item.Name, mItem.Item.Reason]));
        end;
      end;
    end;
    if not mFound then
    begin
      Exit(cTexts[TEditingExtractClassText.NotACandidate].Fmt([mId]));
    end;
  end;
  Result := '';
end;

function TClassExtractionChecks.CheckNeeds: string;
var
  mId, mUsed: Integer;
begin
  // Die neue Klasse kennt die alte nicht: Was wandert, darf nur Gewähltes benutzen.
  for mId in FChosen do
  begin
    for mUsed in UsesOf(FLayout, mId) do
    begin
      if not Has(FChosen, mUsed) then
      begin
        Exit(cTexts[TEditingExtractClassText.NeedsRemaining].Fmt([FLayout.Members[mId].Name,
          FLayout.Members[mUsed].Name, FLayout.Name]));
      end;
    end;
  end;
  Result := '';
end;

function TClassExtractionChecks.CheckOutside: string;
var
  mId: Integer;
begin
  for mId in Moving do
  begin
    // Umgeschriebene Aufrufer von Methoden und Properties erreichen das Mitglied über die Property.
    if TMemberTransfer.UsedOutside(FLayout, FLayout.Members[mId].Name) and not (FRequest.RewriteCallers and
      SeenFromOutside(FLayout, mId)) then
    begin
      Exit(cTexts[TEditingExtractClassText.UsedOutside].Fmt([FLayout.Members[mId].Name]));
    end;
  end;
  Result := '';
end;

function TClassExtractionChecks.CheckRemainingProperties: string;
var
  mIndex: Integer;
  mMember: TClassMember;
  mName: string;
begin
  for mIndex := 0 to High(FLayout.Members) do
  begin
    mMember := FLayout.Members[mIndex];
    if (mMember.Kind <> TClassMemberKind.Property_) or Has(FChosen, mIndex) then
    begin
      Continue;
    end;
    for mName in TArray<string>.Create(mMember.ReadAccessor, mMember.WriteAccessor, mMember.StoredSpecifier) do
    begin
      if (mName <> '') and IsChosenName(mName, True) then
      begin
        Exit(cTexts[TEditingExtractClassText.PropertyNeeds].Fmt([mMember.Name, mName]));
      end;
    end;
  end;
  Result := '';
end;

function TClassExtractionChecks.UsesChosen(ANode: TSyntaxNode; out AName: string): Boolean;
var
  mId: Integer;
begin
  for mId in FChosen do
  begin
    if TSyntaxNode.IdentifierUses(ANode, FLayout.Members[mId].Name) <> nil then
    begin
      AName := FLayout.Members[mId].Name;
      Exit(True);
    end;
  end;
  AName := '';
  Result := False;
end;

function TClassExtractionChecks.CreationIndex(AMember: Integer; ABlock: TSyntaxNode; out AIndex: Integer): Boolean;
var
  mIndex, mOther: Integer;
begin
  // Hinter inherited; ohne inherited am Anfang, außer der Konstruktor ruft einen anderen der Klasse.
  AIndex := -1;
  for mIndex := 0 to ABlock.ChildCount - 1 do
  begin
    if IsInheritedStatement(ABlock[mIndex]) then
    begin
      AIndex := mIndex;
      Exit(True);
    end;
  end;
  for mOther := 0 to High(FLayout.Members) do
  begin
    if (mOther <> AMember) and (FLayout.Members[mOther].Kind = TClassMemberKind.Constructor_) and
      (TSyntaxNode.IdentifierUses(ABlock, FLayout.Members[mOther].Name) <> nil) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

function TClassExtractionChecks.CheckConstruction: string;
var
  mIndex, mCreate, mStatement: Integer;
  mBlock: TSyntaxNode;
  mName: string;
begin
  for mIndex := 0 to High(FLayout.Members) do
  begin
    mBlock := FLayout.Members[mIndex].BodyBlock;
    if not IsLifetimeMember(FLayout.Members[mIndex], TClassMemberKind.Constructor_) or (mBlock = nil) or
      not CreationIndex(mIndex, mBlock, mCreate) then
    begin
      Continue;
    end;
    for mStatement := 0 to mCreate do
    begin
      if UsesChosen(mBlock[mStatement], mName) then
      begin
        Exit(cTexts[TEditingExtractClassText.UsedBeforeCreate].Fmt([FLayout.Members[mIndex].Name, mName, FField]));
      end;
    end;
  end;
  Result := '';
end;

function TClassExtractionChecks.IsFree(AStatement: TSyntaxNode; out AName: string): Boolean;
var
  mText: string;
begin
  // FListe.Free; bzw. FreeAndNil(FListe); mit einem gewählten Feld.
  mText := Trim(FLayout.TextOf(AStatement));
  if mText.EndsWith(';') then
  begin
    mText := Trim(Copy(mText, 1, Length(mText) - 1));
  end;
  AName := '';
  if EndsText('.Free', mText) then
  begin
    AName := Copy(mText, 1, Length(mText) - Length('.Free'));
  end
  else if StartsText('FreeAndNil(', mText) and mText.EndsWith(')') then
  begin
    AName := Copy(mText, Length('FreeAndNil(') + 1, Length(mText) - Length('FreeAndNil(') - 1);
  end;
  AName := Trim(AName);
  if StartsText('Self.', AName) then
  begin
    AName := Copy(AName, Length('Self.') + 1, MaxInt);
  end;
  Result := IsIdentifier(AName) and IsChosenName(AName, True) and
    IsFieldKind(FLayout.Members[MemberOfName(AName)]);
end;

procedure TClassExtractionChecks.CollectFrees;
var
  mIndex, mStatement: Integer;
  mBlock: TSyntaxNode;
  mName: string;
  mRef: TStatementRef;
begin
  FFrees := nil;
  for mIndex := 0 to High(FLayout.Members) do
  begin
    mBlock := FLayout.Members[mIndex].BodyBlock;
    if not IsLifetimeMember(FLayout.Members[mIndex], TClassMemberKind.Destructor_) or (mBlock = nil) then
    begin
      Continue;
    end;
    for mStatement := 0 to mBlock.ChildCount - 1 do
    begin
      if IsFree(mBlock[mStatement], mName) then
      begin
        mRef.Member := mIndex;
        mRef.Node := mBlock[mStatement];
        FFrees := FFrees + [mRef];
      end;
    end;
  end;
end;

function TClassExtractionChecks.IsFreed(ANode: TSyntaxNode): Boolean;
var
  mRef: TStatementRef;
begin
  for mRef in FFrees do
  begin
    if (ANode.StartOffset >= mRef.Node.StartOffset) and (ANode.EndOffset <= mRef.Node.EndOffset) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TClassExtractionChecks.CheckDestruction: string;
var
  mIndex, mStatement, mInherit: Integer;
  mBlock: TSyntaxNode;
  mName: string;
begin
  // Die Freigabe kommt vor inherited: Was danach Gewähltes benutzt, liefe ins Leere.
  for mIndex := 0 to High(FLayout.Members) do
  begin
    mBlock := FLayout.Members[mIndex].BodyBlock;
    if not IsLifetimeMember(FLayout.Members[mIndex], TClassMemberKind.Destructor_) or (mBlock = nil) then
    begin
      Continue;
    end;
    mInherit := mBlock.ChildCount;
    for mStatement := mBlock.ChildCount - 1 downto 0 do
    begin
      if IsInheritedStatement(mBlock[mStatement]) then
      begin
        mInherit := mStatement;
      end;
    end;
    for mStatement := mInherit to mBlock.ChildCount - 1 do
    begin
      if not IsFreed(mBlock[mStatement]) and UsesChosen(mBlock[mStatement], mName) then
      begin
        Exit(cTexts[TEditingExtractClassText.UsedAfterFree].Fmt([FLayout.Members[mIndex].Name, mName, FField]));
      end;
    end;
  end;
  Result := '';
end;

function TClassExtractionChecks.Check(const ACandidates: TArray<TExtractClassCandidate>;
  const ANameInUse: TNameInUse): string;
var
  mId: Integer;
  mName: string;
begin
  Result := CheckNames(ANameInUse);
  if Result = '' then
  begin
    Result := CheckChoice(ACandidates);
  end;
  if Result = '' then
  begin
    Result := CheckNeeds;
  end;
  if Result <> '' then
  begin
    Exit;
  end;
  ChooseForwards;
  CollectFrees;
  Result := CheckOutside;
  if Result = '' then
  begin
    Result := CheckRemainingProperties;
  end;
  if Result = '' then
  begin
    Result := CheckConstruction;
  end;
  if Result = '' then
  begin
    Result := CheckDestruction;
  end;
  if (Result = '') and not HasConstructor and NeedsAfterConstruction and (FLayout.Find('AfterConstruction') <> nil) then
  begin
    Result := cTexts[TEditingExtractClassText.AfterConstructionTaken].Fmt([FLayout.Name]);
  end;
  for mId in FAccessorProperties do
  begin
    for mName in TArray<string>.Create('Get' + FLayout.Members[mId].Name, 'Set' + FLayout.Members[mId].Name) do
    begin
      if (Result = '') and (FLayout.Find(mName) <> nil) then
      begin
        Result := cTexts[TEditingExtractClassText.AccessorTaken].Fmt([FLayout.Name, mName, FLayout.Members[mId].Name]);
      end;
    end;
  end;
end;

function TClassExtractionChecks.HasConstructor: Boolean;
var
  mMember: TClassMember;
begin
  for mMember in FLayout.Members do
  begin
    if IsLifetimeMember(mMember, TClassMemberKind.Constructor_) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TClassExtractionChecks.NeedsAfterConstruction: Boolean;
begin
  Result := (FLayout.Ancestors <> nil) and not SameText(FLayout.Ancestors[0], 'TObject');
end;

end.
