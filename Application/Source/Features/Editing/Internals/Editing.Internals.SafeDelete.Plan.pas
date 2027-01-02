/// <summary>„Sicher löschen“: was ein Löschauftrag umfasst, was dagegen spricht und was sich ändert.</summary>
/// <remarks>
/// Plan zu „Sicher löschen“ (#716) über das ganze Projekt: Verwendungen (Referenzsuche #29 ohne die eigenen Zeilen, in
/// Formularen und Interface-Implementierungen), Überschreibungen in Nachfahren, Folgeschritte (freigewordene
/// Mitglieder, Getter und Setter, uses-Einträge) und die Änderungen je Datei. Was in einer Datei wegfällt, bestimmt
/// TSafeDelete, Befehle und JSON stehen in Editing.Internals.SafeDelete.Protocol.</remarks>
unit Editing.Internals.SafeDelete.Plan;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.ClassLayout,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.References,
  Atlas.Common.Semantics.Contract,
  Editing.Internals.SafeDelete,
  Editing.Internals.WorkspaceChanges;

type
  /// <summary>uses-Kontext einer Datei (wie die uses-Aktionen).</summary>
  TSafeDeleteUsesFunc = reference to function(const AFileName: string): TUsesContext;

  TSafeDeleteChoices = record
    /// <summary>Überschreibungen in Nachfahren mitlöschen.</summary>
    Overrides: Boolean;
    /// <summary>Freigewordenes mitlöschen.</summary>
    Cascade: Boolean;
    /// <summary>Trotz Verwendungen löschen.</summary>
    Force: Boolean;
    /// <summary>Wahl aus dem JSON-Objekt AValue (overrides, cascade, force); alles aus, wenn AValue kein Objekt
    /// ist.</summary>
    class function FromJson(AValue: TJSONValue): TSafeDeleteChoices; static;
  end;

  TSafeDeleteContext = record
    Index: ISymbolIndex;
    /// <summary>Dateien des Projekts für die Referenzsuche, Nachfahren und uses.</summary>
    Files: TArray<string>;
    ReadText: TReferenceReadText;
    /// <summary>Für uses-Folgeschritte und das Löschen einer Unit; nil: ohne diese Prüfungen.</summary>
    UsesFor: TSafeDeleteUsesFunc;
    /// <summary>Antworten auf die Rückfragen; nur Execute wertet sie aus.</summary>
    Choices: TSafeDeleteChoices;
  end;

  TSafeDeleteUsage = record
    FileName: string;
    Position: TTextPosition;
    Text: string;
    /// <summary>code, form, interface, uses oder override.</summary>
    Kind: string;
  end;

  /// <summary>Überschreibung in einem Nachfahren.</summary>
  TSafeDeleteOverride = record
    FileName: string;
    ClassName: string;
    Member: Integer;
    Position: TTextPosition;
    /// <summary>Name des überschriebenen Mitglieds.</summary>
    Name: string;
  end;

  /// <summary>Was ein Löschauftrag umfasst; Prepare und Execute rechnen gleich.</summary>
  TSafeDeletePlan = class
  private
    FResolver: TNameResolver;
    FTree: TSyntaxTree;
    FFileName: string;
    FText: string;
    FContext: TSafeDeleteContext;
    FTrees: TObjectList<TSyntaxTree>;
    /// <summary>Text von AFileName; für die Datei des Ziels der übergebene Stand. False, wenn sie nicht lesbar
    /// ist.</summary>
    function ReadFile(const AFileName: string; out AText: string): Boolean;
    /// <summary>Zeile ALine von AFileName ohne Leerraum am Rand; leer, wenn es sie nicht gibt.</summary>
    function LineText(const AFileName: string; ALine: Integer): string;
    /// <summary>Verwendungen des Symbols an APosition der eigenen Datei im ganzen Projekt, ohne die
    /// Deklaration.</summary>
    function References(const APosition: TTextPosition): TArray<TReferenceLocation>;
    /// <summary>True, wenn die Stelle in den Zeilen liegt, die mit den Zielen wegfallen.</summary>
    function IsOwn(const AFileName: string; const APosition: TTextPosition): Boolean;
    /// <summary>Verwendung merken, je Zeile nur eine; AKind form ersetzt eine schon gemerkte.</summary>
    procedure AddUsage(const AFileName: string; const APosition: TTextPosition; const AText, AKind: string);
    /// <summary>Verwendungen des Ziels außerhalb der eigenen Zeilen sammeln.</summary>
    procedure FindReferences;
    /// <summary>Interfaces suchen, deren Methode das Ziel implementiert; Unklares wird zur Warnung.</summary>
    procedure FindInterfaces(ALayout: TClassLayout);
    /// <summary>Formulardateien der Unit nach dem Ziel durchsuchen; binär gespeicherte werden zur Warnung.</summary>
    procedure FindForms(ALayout: TClassLayout);
    /// <summary>Überschreibungen des Ziels in allen Nachfahren sammeln; nur bei virtuellen Methoden.</summary>
    procedure FindOverrides(ALayout: TClassLayout);
    /// <summary>Mitglieder bestimmen, die nach dem Löschen aller Ziele frei sind.</summary>
    procedure FindCascade(ALayout: TClassLayout);
    /// <summary>Getter und Setter der Property AProperty, die nur sie benutzt.</summary>
    procedure FreeAccessors(ALayout: TClassLayout; AProperty: Integer; const ADeleted: TArray<Integer>);
    /// <summary>Dateien suchen, die die Unit einbinden: nur uses-Eintrag oder echte Verwendung.</summary>
    procedure FindUnitUsers;
    /// <summary>Freigewordene Mitglieder als Löschziele.</summary>
    function CascadeTargets: TArray<TSafeDeleteTarget>;
    /// <summary>uses-Einträge, die erst mit dem Text ANewText unbenutzt sind.</summary>
    function NewlyUnused(const ANewText: string): TArray<string>;
    /// <summary>Änderungen, die AUnits aus den uses-Klauseln von AText entfernen; False, wenn das nicht
    /// gelingt.</summary>
    function UnitEdits(const AText: string; AFileTree: TSyntaxTree; const AUnits: TArray<string>;
      out AEdits: TArray<TTextEdit>): Boolean;
    /// <summary>Baum von AFileName: der eigene oder ein neu gelesener, den der Plan freigibt.</summary>
    function FileTreeOf(const AFileName, AText: string): TSyntaxTree;
    /// <summary>True, wenn das Mitglied AIndex außerhalb der gelöschten Zeilen verwendet wird.</summary>
    function UsedElsewhere(ALayout: TClassLayout; AIndex: Integer): Boolean;
    /// <summary>Unit samt Formulardateien löschen und ihre uses-Einträge in UsesFiles entfernen.</summary>
    procedure DeleteUnit(AChanges: TWorkspaceChanges);
    /// <summary>Überschreibungen in den übrigen Dateien löschen; die in der Datei des Ziels übernimmt
    /// NewText.</summary>
    procedure DeleteOverrides(AChanges: TWorkspaceChanges);
    /// <summary>Ziele an APositions bestimmen; EJsonRpcError, wenn dort nichts oder nicht dieselbe Klasse
    /// steht.</summary>
    procedure FindTargets(const APositions: TArray<TTextPosition>);
    /// <summary>Das gerade gesetzte Target prüfen: Verwendungen, Warnungen, Interfaces, Formulare,
    /// Überschreibungen.</summary>
    procedure AnalyzeTarget;
  public
    /// <summary>Das erste Ziel; während der Prüfung das gerade geprüfte.</summary>
    Target: TSafeDeleteTarget;
    /// <summary>Alle Ziele; mehrere nur als Mitglieder derselben Klasse (#2578).</summary>
    Targets: TArray<TSafeDeleteTarget>;
    OwnSpans: TArray<TLineSpan>;
    Usages: TArray<TSafeDeleteUsage>;
    Overrides: TArray<TSafeDeleteOverride>;
    /// <summary>Freigewordene Mitglieder der Klasse des Ziels (Indizes in ihrem Layout).</summary>
    Freed: TArray<Integer>;
    /// <summary>uses-Einträge, die nach dem Löschen (samt Folgeschritten) unbenutzt sind.</summary>
    FreedUnits: TArray<string>;
    /// <summary>Beim Löschen einer Unit: Dateien, aus deren uses sie wegfällt.</summary>
    UsesFiles: TArray<string>;
    Warnings: TArray<string>;
    /// <summary>Plan für die Datei AFileName mit dem Text AText; AResolver und ATree bleiben beim Aufrufer.</summary>
    constructor Create(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName, AText: string;
      const AContext: TSafeDeleteContext);
    destructor Destroy; override;
    /// <summary>Ziel finden und alles prüfen; EJsonRpcError, wenn dort nichts zu löschen ist.</summary>
    procedure Analyze(const APositions: TArray<TTextPosition>);
    /// <summary>Text der Datei des Ziels nach dem Löschen von Ziel, Überschreibungen dort und (mit ACascade)
    /// Folgeschritten.</summary>
    function NewText(AOverrides, ACascade: Boolean): string;
    /// <summary>Alle Änderungen.</summary>
    procedure Build(const AChoices: TSafeDeleteChoices; AChanges: TWorkspaceChanges);
    /// <summary>Namen der Folgeschritte für die Rückfrage.</summary>
    function CascadeNames: TArray<string>;
    /// <summary>Namen aller Ziele, mit Komma getrennt.</summary>
    function Names: string;
  end;

implementation

uses
  Atlas.Common.Semantics.UsesActions,
  System.StrUtils,
  Atlas.Text.Lines,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.Parser,
  Atlas.Common.Dfm.FormFiles,
  Atlas.Common.Semantics.InlineAccessor,
  Editing.Internals.MemberTransfer,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Atlas.Text.PathKeys;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TSafeDeletePlanText = (IsMappedToAnInterface, WhetherImplementsAMethodOf, IsStoredAsBinaryAnd,
    FormBelongsToTheClass, ThereIsNothingHereThat, IsPublishedFormsAndRTTI, OverridesAnInheritedMethodCalls,
    AfterDeletingNoLongerParses, TheUsesEntryInCould, UsesSymbolsFrom, Includes, Implements, OnlyMembersOfOneClass);

const
  cTexts: array[TSafeDeletePlanText] of TAtlasText = (
    (De: '%s ist einer Interface-Methode zugeordnet.'; En: '%s is mapped to an interface method.'),
    (De: 'Ob %s eine Methode von %s implementiert, ist unbekannt.';
     En: 'Whether %s implements a method of %s is unknown.'),
    (De: '%s ist binär gespeichert und wurde nicht geprüft.'; En: '%s is stored as binary and was not checked.'),
    (De: 'Formular %s gehört zur Klasse.'; En: 'Form %s belongs to the class.'),
    (De: 'Hier steht nichts, das Atlas sicher löschen kann.';
     En: 'There is nothing here that Atlas can safely delete.'),
    (De: '%s ist published: Formulare und RTTI können es ansprechen.';
     En: '%s is published: forms and RTTI can address it.'),
    (De: '%s überschreibt eine geerbte Methode: Aufrufe gehen danach an den Vorfahren.';
     En: '%s overrides an inherited method: calls then go to the ancestor.'),
    (De: 'Nach dem Löschen parst %s nicht mehr fehlerfrei (Zeile %d: %s).';
     En: 'After deleting, %s no longer parses without errors (line %d: %s).'),
    (De: 'Der uses-Eintrag in %s ließ sich nicht entfernen.'; En: 'The uses entry in %s could not be removed.'),
    (De: '%s benutzt Symbole aus %s.'; En: '%s uses symbols from %s.'),
    (De: '%s bindet %s ein.'; En: '%s includes %s.'),
    (De: '%s.%s implementiert %s.%s.'; En: '%s.%s implements %s.%s.'),
    (De: 'Gemeinsam löschen lassen sich nur Mitglieder derselben Klasse.';
     En: 'Only members of the same class can be deleted together.'));

{$SCOPEDENUMS OFF}

function Fail(const AMessage: string): EJsonRpcError;
begin
  Result := EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, AMessage);
end;

function InSpans(const ASpans: TArray<TLineSpan>; ALine: Integer): Boolean;
var
  mSpan: TLineSpan;
begin
  for mSpan in ASpans do
  begin
    if mSpan.Contains(ALine) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TSafeDeleteChoices }

class function TSafeDeleteChoices.FromJson(AValue: TJSONValue): TSafeDeleteChoices;
begin
  Result := Default(TSafeDeleteChoices);
  if not (AValue is TJSONObject) then
  begin
    Exit;
  end;
  Result.Overrides := TJsonRead.Flag(TJSONObject(AValue), 'overrides');
  Result.Cascade := TJsonRead.Flag(TJSONObject(AValue), 'cascade');
  Result.Force := TJsonRead.Flag(TJSONObject(AValue), 'force');
end;

{ TSafeDeletePlan }

constructor TSafeDeletePlan.Create(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName, AText: string;
  const AContext: TSafeDeleteContext);
begin
  inherited Create;
  FResolver := AResolver;
  FTree := ATree;
  FFileName := AFileName;
  FText := AText;
  FContext := AContext;
  FTrees := TObjectList<TSyntaxTree>.Create(True);
end;

destructor TSafeDeletePlan.Destroy;
begin
  FTrees.Free;
  inherited;
end;

function TSafeDeletePlan.ReadFile(const AFileName: string; out AText: string): Boolean;
begin
  if TPathKeys.Same(AFileName, FFileName) then
  begin
    AText := FText;
    Exit(True);
  end;
  AText := '';
  Result := Assigned(FContext.ReadText) and FContext.ReadText(AFileName, AText);
end;

function TSafeDeletePlan.LineText(const AFileName: string; ALine: Integer): string;
var
  mText: string;
  mLines: TArray<string>;
begin
  Result := '';
  if not ReadFile(AFileName, mText) then
  begin
    Exit;
  end;
  mLines := TTextLines.SplitLines(mText);
  if (ALine >= 0) and (ALine <= High(mLines)) then
  begin
    Result := Trim(mLines[ALine]);
  end;
end;

function TSafeDeletePlan.References(const APosition: TTextPosition): TArray<TReferenceLocation>;
begin
  Result := TReferences.Find(FResolver, FContext.Index, FTree, TReferenceSearch.Create(FFileName, APosition,
    False, FContext.Files, FContext.ReadText));
end;

function TSafeDeletePlan.IsOwn(const AFileName: string; const APosition: TTextPosition): Boolean;
begin
  Result := TPathKeys.Same(AFileName, FFileName) and InSpans(OwnSpans, APosition.Line);
end;

procedure TSafeDeletePlan.AddUsage(const AFileName: string; const APosition: TTextPosition; const AText,
  AKind: string);
var
  mUsage: TSafeDeleteUsage;
  mIndex: Integer;
begin
  // Die Referenzsuche findet Formulare mit; die Formularprüfung beschreibt dieselbe Stelle genauer.
  for mIndex := 0 to High(Usages) do
  begin
    if TPathKeys.Same(Usages[mIndex].FileName, AFileName) and (Usages[mIndex].Position.Line = APosition.Line) then
    begin
      if AKind = 'form' then
      begin
        Usages[mIndex].Text := AText;
        Usages[mIndex].Kind := AKind;
      end;
      Exit;
    end;
  end;
  mUsage.FileName := AFileName;
  mUsage.Position := APosition;
  mUsage.Text := AText;
  mUsage.Kind := AKind;
  Usages := Usages + [mUsage];
end;

procedure TSafeDeletePlan.FindReferences;
var
  mLocation: TReferenceLocation;
begin
  for mLocation in References(Target.NameRange.StartPos) do
  begin
    if not IsOwn(mLocation.FileName, mLocation.Range.StartPos) then
    begin
      AddUsage(mLocation.FileName, mLocation.Range.StartPos,
        LineText(mLocation.FileName, mLocation.Range.StartPos.Line),
        'code');
    end;
  end;
end;

procedure TSafeDeletePlan.FindInterfaces(ALayout: TClassLayout);
var
  mInterfaces: TInterfaceDeclares;
  mAnswer: TInterfaceAnswer;
  mIndex: Integer;
begin
  if Target.Kind <> TSafeDeleteKind.Method then
  begin
    Exit;
  end;
  if TInlineAccessor.IsResolution(ALayout, Target.Name) then
  begin
    AddUsage(FFileName, Target.NameRange.StartPos, cTexts[TSafeDeletePlanText.IsMappedToAnInterface].Fmt([Target.Name]),
      'interface');
  end;
  mInterfaces := TInlineAccessor.IndexInterfaces(FContext.Index);
  for mIndex := 0 to High(ALayout.Ancestors) do
  begin
    mAnswer := TInlineAccessor.LocalInterfaceDeclares(FTree, ALayout.Ancestors[mIndex], Target.Name);
    if (mAnswer = TInterfaceAnswer.Unknown) and Assigned(mInterfaces) then
    begin
      mAnswer := mInterfaces(ALayout.Ancestors[mIndex], Target.Name);
    end;
    if mAnswer = TInterfaceAnswer.Yes then
    begin
      AddUsage(FFileName, Target.NameRange.StartPos, cTexts[TSafeDeletePlanText.Implements].Fmt([ALayout.Name,
        Target.Name, ALayout.Ancestors[mIndex], Target.Name]), 'interface');
    end
    else if (mAnswer = TInterfaceAnswer.Unknown) and ((mIndex > 0) or
      TInlineAccessor.IsLocalInterface(FTree, ALayout.Ancestors[mIndex])) then
    begin
      Warnings := Warnings + [cTexts[TSafeDeletePlanText.WhetherImplementsAMethodOf].Fmt([Target.Name,
        ALayout.Ancestors[mIndex]])];
    end;
  end;
end;

procedure TSafeDeletePlan.FindForms(ALayout: TClassLayout);
var
  mForm, mText, mName: string;
  mDocument: TDfmDocument;

  procedure Walk(AObject: TDfmObject; ARoot: Boolean);
  var
    mChild: TDfmObject;
    mItem: TDfmProperty;
  begin
    if (Target.Kind = TSafeDeleteKind.Field) and not ARoot and SameText(AObject.Name, mName) then
    begin
      AddUsage(mForm, AObject.NameRange.StartPos, Format('object %s: %s', [AObject.Name, AObject.TypeName]), 'form');
    end;
    for mItem in AObject.Properties do
    begin
      if (Target.Kind = TSafeDeleteKind.Method) and mItem.IsEvent and SameText(mItem.Value, mName) then
      begin
        AddUsage(mForm, mItem.NameRange.StartPos, Format('%s.%s = %s',
          [AObject.DisplayName, mItem.Name, mItem.Value]), 'form');
      end
      else if (Target.Kind = TSafeDeleteKind.Property_) and ARoot and SameText(mItem.Name, mName) then
      begin
        AddUsage(mForm, mItem.NameRange.StartPos, Format('%s = %s', [mItem.Name, mItem.Value]), 'form');
      end;
    end;
    for mChild in AObject.Children do
    begin
      Walk(mChild, False);
    end;
  end;

begin
  mName := Target.Name;
  for mForm in TFormFiles.FormFiles(FFileName, FText) do
  begin
    if not ReadFile(mForm, mText) or not ContainsText(mText, mName) then
    begin
      Continue;
    end;
    if TFileEncoding.IsBinaryFormFile(mForm) then
    begin
      Warnings := Warnings + [cTexts[TSafeDeletePlanText.IsStoredAsBinaryAnd].Fmt([ExtractFileName(mForm)])];
      Continue;
    end;
    mDocument := TDfmParser.Parse(mText);
    try
      if (mDocument.Root = nil) or not SameText(mDocument.Root.TypeName, ALayout.Name) then
      begin
        Continue;
      end;
      if Target.Kind = TSafeDeleteKind.Type_ then
      begin
        AddUsage(mForm, mDocument.Root.TypeRange.StartPos, cTexts[TSafeDeletePlanText.FormBelongsToTheClass].Fmt([
          ExtractFileName(mForm)]), 'form');
      end
      else
      begin
        Walk(mDocument.Root, True);
      end;
    finally
      mDocument.Free;
    end;
  end;
end;

/// <summary>Überschreibungen von AName mit den Parametern AParameters in der Klasse ALocation des Baums
/// AFileTree.</summary>
function OverridesIn(AFileTree: TSyntaxTree; const AText: string; const ALocation: TSymbolLocation;
  const AName, AParameters: string): TArray<TSafeDeleteOverride>;
var
  mDecl: TSyntaxNode;
  mLayout: TClassLayout;
  mIndex: Integer;
  mHit: TSafeDeleteOverride;
begin
  Result := nil;
  mDecl := TClassLayout.DeclNamed(AFileTree, ALocation.Symbol.Name);
  if mDecl = nil then
  begin
    Exit;
  end;
  mLayout := TClassLayout.Read(AFileTree, AText, mDecl);
  try
    for mIndex in mLayout.Find(AName) do
    begin
      if mLayout.Members[mIndex].HasDirective('override') and (mLayout.Members[mIndex].Parameters = AParameters) then
      begin
        mHit.FileName := ALocation.FileName;
        mHit.ClassName := mLayout.Name;
        mHit.Member := mIndex;
        mHit.Position := mLayout.Members[mIndex].Node.StartPos;
        mHit.Name := AName;
        Result := Result + [mHit];
      end;
    end;
  finally
    mLayout.Free;
  end;
end;

procedure TSafeDeletePlan.FindOverrides(ALayout: TClassLayout);
var
  mQueue, mSeen: TArray<string>;
  mCurrent, mText, mParameters: string;
  mLocation: TSymbolLocation;
begin
  if (Target.Kind <> TSafeDeleteKind.Method) or not Target.IsVirtual or (FContext.Index = nil) then
  begin
    Exit;
  end;
  mParameters := ALayout.Members[Target.Member].Parameters;
  mQueue := [ALayout.Name];
  mSeen := [ALayout.Name];
  while mQueue <> nil do
  begin
    mCurrent := mQueue[0];
    Delete(mQueue, 0, 1);
    for mLocation in FContext.Index.Descendants(mCurrent) do
    begin
      if IndexText(mLocation.Symbol.Name, mSeen) >= 0 then
      begin
        Continue;
      end;
      mSeen := mSeen + [mLocation.Symbol.Name];
      mQueue := mQueue + [mLocation.Symbol.Name];
      if ReadFile(mLocation.FileName, mText) then
      begin
        Overrides := Overrides + OverridesIn(FileTreeOf(mLocation.FileName, mText), mText, mLocation, Target.Name,
          mParameters);
      end;
    end;
  end;
end;

procedure TSafeDeletePlan.FindCascade(ALayout: TClassLayout);
var
  mDeleted: TArray<Integer>;
  mItem: TSafeDeleteTarget;
begin
  mDeleted := nil;
  for mItem in Targets do
  begin
    mDeleted := mDeleted + [mItem.Member];
  end;
  Freed := TSafeDelete.FreedMembers(ALayout, mDeleted);
  for mItem in Targets do
  begin
    if mItem.Kind = TSafeDeleteKind.Property_ then
    begin
      FreeAccessors(ALayout, mItem.Member, mDeleted);
    end;
  end;
end;

procedure TSafeDeletePlan.FreeAccessors(ALayout: TClassLayout; AProperty: Integer; const ADeleted: TArray<Integer>);
var
  mMember: TClassMember;
  mAccessor: string;
  mIndex: Integer;
begin
  // Getter und Setter, die nicht privat sind: frei, wenn die Referenzsuche nur die Property findet.
  mMember := ALayout.Members[AProperty];
  for mAccessor in TArray<string>.Create(mMember.ReadAccessor, mMember.WriteAccessor) do
  begin
    for mIndex in ALayout.Find(mAccessor) do
    begin
      if not TMemberTransfer.Has(Freed, mIndex) and not TMemberTransfer.Has(ADeleted, mIndex) and
        (ALayout.Members[mIndex].Kind = TClassMemberKind.Method) and not ALayout.Members[mIndex].IsVirtual and
        not UsedElsewhere(ALayout, mIndex) then
      begin
        Freed := Freed + [mIndex];
      end;
    end;
  end;
end;

function TSafeDeletePlan.CascadeTargets: TArray<TSafeDeleteTarget>;
var
  mDecl: TSyntaxNode;
  mLayout: TClassLayout;
  mIndex: Integer;
begin
  Result := nil;
  if Freed = nil then
  begin
    Exit;
  end;
  mDecl := TClassLayout.DeclNamed(FTree, Target.ClassName);
  if mDecl = nil then
  begin
    Exit;
  end;
  mLayout := TClassLayout.Read(FTree, FText, mDecl);
  try
    for mIndex in Freed do
    begin
      Result := Result + [TSafeDelete.ForMember(mLayout, mIndex)];
    end;
  finally
    mLayout.Free;
  end;
end;

function TSafeDeletePlan.NewlyUnused(const ANewText: string): TArray<string>;
var
  mUses_: TUsesContext;
  mBefore, mAfter: TArray<string>;
  mCheck: TSyntaxTree;
  mName: string;
begin
  Result := nil;
  if not Assigned(FContext.UsesFor) then
  begin
    Exit;
  end;
  mUses_ := FContext.UsesFor(FFileName);
  if not Assigned(mUses_.Info) then
  begin
    Exit;
  end;
  // Mit Namensauflösung wie "ungenutzte uses" (#1925).
  mBefore := TUsesActions.UnusedUnits(FTree.Tokens, mUses_.Info, mUses_.Keep, mUses_.Resolution(FText, nil));
  mCheck := TSyntaxTreeCache.Parse(ANewText);
  try
    mAfter := TUsesActions.UnusedUnits(mCheck.Tokens, mUses_.Info, mUses_.Keep, mUses_.Resolution(ANewText, nil));
  finally
    mCheck.Free;
  end;
  for mName in mAfter do
  begin
    if IndexText(mName, mBefore) < 0 then
    begin
      Result := Result + [mName];
    end;
  end;
end;

/// <summary>True, wenn ein Bezeichner in ATokens AUnitName heißt.</summary>
function NamesUnit(const ATokens: TArray<TPascalToken>; const AUnitName: string): Boolean;
var
  mToken: TPascalToken;
begin
  for mToken in ATokens do
  begin
    if (mToken.Kind = TPascalTokenKind.Identifier) and SameText(mToken.Text, AUnitName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Ungenutzte uses-Einträge in ATokens, wenn AUnitName samt initialization wegfällt (dieselbe Analyse
/// wie "ungenutzte uses"); leer ohne Auskunft über Units.</summary>
function UnusedWithout(const AUses: TUsesContext; const ATokens: TArray<TPascalToken>;
  const AUnitName: string): TArray<string>;
var
  mInfo: TUsesUnitInfoFunc;
  mUnitName: string;
begin
  Result := nil;
  mInfo := AUses.Info;
  if not Assigned(mInfo) then
  begin
    Exit;
  end;
  mUnitName := AUnitName;
  Result := TUsesActions.UnusedUnits(ATokens,
    function(const AName: string): TUsesUnitInfo
    begin
      Result := mInfo(AName);
      // Ihre initialization verschwindet mit ihr.
      if SameText(AName, mUnitName) then
      begin
        Result.HasInitialization := False;
      end;
    end, nil);
end;

procedure TSafeDeletePlan.FindUnitUsers;
var
  mFileName, mText, mUnitName: string;
  mFileTree: TSyntaxTree;
begin
  mUnitName := Target.Name;
  for mFileName in FContext.Files do
  begin
    if TPathKeys.Same(mFileName, FFileName) or not SameText(ExtractFileExt(mFileName), '.pas') or
      not ReadFile(mFileName, mText) or not ContainsText(mText, mUnitName) then
    begin
      Continue;
    end;
    mFileTree := FileTreeOf(mFileName, mText);
    // Steht die Unit in einer uses-Liste?
    if not NamesUnit(mFileTree.Tokens, mUnitName) then
    begin
      Continue;
    end;
    // Nur der uses-Eintrag fällt mit weg; sonst ist es eine Verwendung.
    if Assigned(FContext.UsesFor) and (IndexText(mUnitName, UnusedWithout(FContext.UsesFor(mFileName),
      mFileTree.Tokens, mUnitName)) >= 0) then
    begin
      UsesFiles := UsesFiles + [mFileName];
    end
    else if Assigned(FContext.UsesFor) then
    begin
      AddUsage(mFileName, TTextPosition.Create(0, 0), cTexts[TSafeDeletePlanText.UsesSymbolsFrom].Fmt([
        ExtractFileName(mFileName), mUnitName]), 'uses');
    end
    else
    begin
      AddUsage(mFileName, TTextPosition.Create(0, 0), cTexts[TSafeDeletePlanText.Includes].Fmt([
        ExtractFileName(mFileName),
        mUnitName]), 'uses');
    end;
  end;
end;

function TSafeDeletePlan.UnitEdits(const AText: string; AFileTree: TSyntaxTree; const AUnits: TArray<string>;
  out AEdits: TArray<TTextEdit>): Boolean;
var
  mLineBreak: string;
begin
  mLineBreak := #10;
  if Pos(#13#10, AText) > 0 then
  begin
    mLineBreak := #13#10;
  end;
  Result := TUsesActions.RemoveUnits(AFileTree.Tokens, AText, AUnits, mLineBreak, AEdits);
end;

function TSafeDeletePlan.FileTreeOf(const AFileName, AText: string): TSyntaxTree;
begin
  if TPathKeys.Same(AFileName, FFileName) then
  begin
    Exit(FTree);
  end;
  Result := TSyntaxTreeCache.Parse(AText);
  FTrees.Add(Result);
end;

function TSafeDeletePlan.UsedElsewhere(ALayout: TClassLayout; AIndex: Integer): Boolean;
var
  mSpans: TArray<TLineSpan>;
  mLocation: TReferenceLocation;
begin
  mSpans := TSafeDelete.OwnLines(FTree, FText, TSafeDelete.ForMember(ALayout, AIndex)) + OwnSpans;
  for mLocation in References(TSafeDelete.ForMember(ALayout, AIndex).NameRange.StartPos) do
  begin
    if not TPathKeys.Same(mLocation.FileName, FFileName) or not InSpans(mSpans, mLocation.Range.StartPos.Line) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Ziele der Überschreibungen AOverrides in der Datei AFileName mit dem Baum AFileTree.</summary>
function OverrideTargets(AFileTree: TSyntaxTree; const AText, AFileName: string;
  const AOverrides: TArray<TSafeDeleteOverride>): TArray<TSafeDeleteTarget>;
var
  mHit: TSafeDeleteOverride;
  mDecl: TSyntaxNode;
  mLayout: TClassLayout;
begin
  Result := nil;
  for mHit in AOverrides do
  begin
    if not TPathKeys.Same(mHit.FileName, AFileName) then
    begin
      Continue;
    end;
    mDecl := TClassLayout.DeclNamed(AFileTree, mHit.ClassName);
    if mDecl = nil then
    begin
      Continue;
    end;
    mLayout := TClassLayout.Read(AFileTree, AText, mDecl);
    try
      Result := Result + [TSafeDelete.ForMember(mLayout, mHit.Member)];
    finally
      mLayout.Free;
    end;
  end;
end;

procedure TSafeDeletePlan.DeleteUnit(AChanges: TWorkspaceChanges);
var
  mFileName, mText, mForm: string;
  mEdits: TArray<TTextEdit>;
begin
  for mFileName in UsesFiles do
  begin
    if not ReadFile(mFileName, mText) then
    begin
      Continue;
    end;
    if UnitEdits(mText, FileTreeOf(mFileName, mText), [Target.Name], mEdits) then
    begin
      AChanges.Add(mFileName, mEdits);
    end
    else
    begin
      AChanges.Warn(cTexts[TSafeDeletePlanText.TheUsesEntryInCould].Fmt([ExtractFileName(mFileName)]));
    end;
  end;
  AChanges.DeleteFile(FFileName);
  for mForm in TFormFiles.FormFiles(FFileName, FText) do
  begin
    if ReadFile(mForm, mText) then
    begin
      AChanges.DeleteFile(mForm);
    end;
  end;
end;

/// <summary>True, wenn ATargets ein Ziel an derselben Stelle wie ATarget enthält.</summary>
function HasTarget(const ATargets: TArray<TSafeDeleteTarget>; const ATarget: TSafeDeleteTarget): Boolean;
var
  mItem: TSafeDeleteTarget;
begin
  for mItem in ATargets do
  begin
    if (mItem.NameRange.StartPos.Line = ATarget.NameRange.StartPos.Line) and
      (mItem.NameRange.StartPos.Character = ATarget.NameRange.StartPos.Character) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>True, wenn alle ATargets Mitglieder derselben Klasse sind.</summary>
function OneClass(const ATargets: TArray<TSafeDeleteTarget>): Boolean;
var
  mItem: TSafeDeleteTarget;
begin
  for mItem in ATargets do
  begin
    if (mItem.Member < 0) or not SameText(mItem.ClassName, ATargets[0].ClassName) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

procedure TSafeDeletePlan.FindTargets(const APositions: TArray<TTextPosition>);
var
  mPosition: TTextPosition;
  mFound: TSafeDeleteTarget;
  mReason: string;
begin
  Targets := nil;
  for mPosition in APositions do
  begin
    if not TSafeDelete.Find(FTree, FText, mPosition, mFound, mReason) then
    begin
      if mReason = '' then
      begin
        mReason := cTexts[TSafeDeletePlanText.ThereIsNothingHereThat].Text;
      end;
      raise Fail(mReason);
    end;
    if not HasTarget(Targets, mFound) then
    begin
      Targets := Targets + [mFound];
    end;
  end;
  if Targets = nil then
  begin
    raise Fail(cTexts[TSafeDeletePlanText.ThereIsNothingHereThat].Text);
  end;
  if (Length(Targets) > 1) and not OneClass(Targets) then
  begin
    raise Fail(cTexts[TSafeDeletePlanText.OnlyMembersOfOneClass].Text);
  end;
  Target := Targets[0];
end;

procedure TSafeDeletePlan.Analyze(const APositions: TArray<TTextPosition>);
var
  mItem: TSafeDeleteTarget;
  mDecl: TSyntaxNode;
  mLayout: TClassLayout;
begin
  FindTargets(APositions);
  if Target.Kind = TSafeDeleteKind.Unit_ then
  begin
    FindUnitUsers;
    Exit;
  end;
  // Erst alle eigenen Zeilen: Verwendungen untereinander zählen nicht.
  OwnSpans := nil;
  for mItem in Targets do
  begin
    OwnSpans := OwnSpans + TSafeDelete.OwnLines(FTree, FText, mItem);
  end;
  for mItem in Targets do
  begin
    Target := mItem;
    AnalyzeTarget;
  end;
  Target := Targets[0];
  mDecl := nil;
  if Target.Member >= 0 then
  begin
    mDecl := TClassLayout.DeclNamed(FTree, Target.ClassName);
  end;
  if mDecl <> nil then
  begin
    mLayout := TClassLayout.Read(FTree, FText, mDecl);
    try
      FindCascade(mLayout);
    finally
      mLayout.Free;
    end;
  end;
  FreedUnits := NewlyUnused(NewText(True, True));
end;

procedure TSafeDeletePlan.AnalyzeTarget;
var
  mDecl: TSyntaxNode;
  mLayout: TClassLayout;
begin
  FindReferences;
  if Target.IsPublished then
  begin
    Warnings := Warnings + [cTexts[TSafeDeletePlanText.IsPublishedFormsAndRTTI].Fmt([Target.Name])];
  end;
  if Target.IsOverride then
  begin
    Warnings := Warnings + [cTexts[TSafeDeletePlanText.OverridesAnInheritedMethodCalls].Fmt([Target.Name])];
  end;
  if Target.Kind = TSafeDeleteKind.Type_ then
  begin
    mDecl := Target.Node;
  end
  else
  begin
    mDecl := TClassLayout.DeclNamed(FTree, Target.ClassName);
  end;
  if (Target.ClassName <> '') or ((Target.Kind = TSafeDeleteKind.Type_) and (TClassLayout.DeclAt(FTree,
    Target.Node.StartPos.Line, True) = Target.Node)) then
  begin
    if mDecl = nil then
    begin
      Exit;
    end;
    mLayout := TClassLayout.Read(FTree, FText, mDecl);
    try
      FindForms(mLayout);
      if Target.Member >= 0 then
      begin
        FindInterfaces(mLayout);
        FindOverrides(mLayout);
      end;
    finally
      mLayout.Free;
    end;
  end;
end;

function TSafeDeletePlan.NewText(AOverrides, ACascade: Boolean): string;
var
  mTargets: TArray<TSafeDeleteTarget>;
begin
  mTargets := Copy(Targets);
  if ACascade then
  begin
    mTargets := mTargets + CascadeTargets;
  end;
  if AOverrides then
  begin
    mTargets := mTargets + OverrideTargets(FTree, FText, FFileName, Overrides);
  end;
  Result := TTextChanges.Apply(FText, TSafeDelete.Edits(FTree, FText, mTargets));
end;

/// <summary>EJsonRpcError, wenn ANew mehr Parserfehler hat als AOld.</summary>
procedure CheckParses(const AFileName, AOld, ANew: string);
var
  mDiagnostic: TSyntaxDiagnostic;
begin
  if TSyntaxTreeCache.MoreErrors(AOld, ANew, mDiagnostic) then
  begin
    raise Fail(cTexts[TSafeDeletePlanText.AfterDeletingNoLongerParses].Fmt([ExtractFileName(AFileName),
      mDiagnostic.StartPos.Line + 1, mDiagnostic.Message]));
  end;
end;

procedure TSafeDeletePlan.DeleteOverrides(AChanges: TWorkspaceChanges);
var
  mHit: TSafeDeleteOverride;
  mDone: TArray<string>;
  mText, mChanged: string;
  mFileTree: TSyntaxTree;
begin
  // Überschreibungen in anderen Dateien, je Datei in einem Schritt.
  mDone := nil;
  for mHit in Overrides do
  begin
    if TPathKeys.Same(mHit.FileName, FFileName) or (IndexText(mHit.FileName, mDone) >= 0) or
      not ReadFile(mHit.FileName, mText) then
    begin
      Continue;
    end;
    mDone := mDone + [mHit.FileName];
    mFileTree := FileTreeOf(mHit.FileName, mText);
    mChanged := TTextChanges.Apply(mText, TSafeDelete.Edits(mFileTree, mText, OverrideTargets(mFileTree, mText,
      mHit.FileName, Overrides)));
    CheckParses(mHit.FileName, mText, mChanged);
    AChanges.Add(mHit.FileName, TTextChanges.Diff(mText, mChanged));
  end;
end;

procedure TSafeDeletePlan.Build(const AChoices: TSafeDeleteChoices; AChanges: TWorkspaceChanges);
var
  mChanged: string;
  mFileTree: TSyntaxTree;
  mEdits: TArray<TTextEdit>;
begin
  if Target.Kind = TSafeDeleteKind.Unit_ then
  begin
    DeleteUnit(AChanges);
    Exit;
  end;
  mChanged := NewText(AChoices.Overrides, AChoices.Cascade);
  if AChoices.Cascade and (FreedUnits <> nil) then
  begin
    mFileTree := TSyntaxTreeCache.Parse(mChanged);
    FTrees.Add(mFileTree);
    if UnitEdits(mChanged, mFileTree, FreedUnits, mEdits) then
    begin
      mChanged := TTextChanges.Apply(mChanged, mEdits);
    end;
  end;
  CheckParses(FFileName, FText, mChanged);
  AChanges.Add(FFileName, TTextChanges.Diff(FText, mChanged));
  if AChoices.Overrides then
  begin
    DeleteOverrides(AChanges);
  end;
end;

function TSafeDeletePlan.CascadeNames: TArray<string>;
var
  mItem: TSafeDeleteTarget;
begin
  Result := nil;
  for mItem in CascadeTargets do
  begin
    Result := Result + [mItem.Name];
  end;
end;

function TSafeDeletePlan.Names: string;
var
  mItem: TSafeDeleteTarget;
begin
  Result := '';
  for mItem in Targets do
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + mItem.Name;
  end;
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.SafeDelete.Plan', cTexts);

end.
