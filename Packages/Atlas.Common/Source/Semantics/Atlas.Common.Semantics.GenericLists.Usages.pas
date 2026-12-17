/// <summary>Dritte Stufe der Listenumwandlung: Verwendungen der Liste sammeln und einordnen.</summary>
/// <remarks>
/// Dritte Stufe der Listenumwandlung (#1105, #1106): alle Verwendungen der Liste in einer Datei sammeln und einordnen.
/// Lesezugriffe (L[I], L.Items[I], First, Pop, for … in) brauchen einen Cast, der entfällt; Elemente, die
/// hineinkommen, merkt sich die Stufe mit ihrem Typ; Weitergabe, with und Mitglieder ohne Gegenstück verhindern die
/// Umwandlung. Mitglieder mit anderem Namen (Push → Enqueue) werden umbenannt, Schleifenvariablen bekommen den Typ
/// T.</remarks>
unit Atlas.Common.Semantics.GenericLists.Usages;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.GenericLists.Source,
  Atlas.Common.Semantics.GenericLists.State,
  Atlas.Common.Semantics.GenericLists.Declarations;

type
  /// <summary>Verwendungen der Liste einsammeln und einordnen.</summary>
  TGenericListUsages = class(TGenericListDeclarations)
  private
    /// <summary>Gesuchte Namen in der Datei AFileIndex: in der eigenen die Liste und ihre Properties, in weiteren Units
    /// die ExternalNames.</summary>
    function UseNames(AFileIndex: Integer): TArray<string>;
    /// <summary>Besucher für den Baum der Datei AFileIndex, der VisitUse für jeden Knoten ruft.</summary>
    function UseVisitor(AFileIndex: Integer; const ANames: TArray<string>): TSyntaxNodeVisit;
    /// <summary>Prüft ANode als mögliche Verwendung und ordnet sie ein; scheitert bei einer nicht auflösbaren
    /// Verwendung. False beendet den Abstieg (nach Fehlschlag oder unter einer Verwendung).</summary>
    function VisitUse(AFileIndex: Integer; const ANames: TArray<string>; ANode: TSyntaxNode): Boolean;
    /// <summary>Ist ANode ein schlichter Name aus ANames, aber kein Mitglied der Liste selbst?</summary>
    function IsCandidate(ANode: TSyntaxNode; const ANames: TArray<string>): Boolean;
    /// <summary>Ist ANode ein lesendes oder neutrales Mitglied der Liste (L.Items), dessen Name zufällig auch in ANames
    /// steht?</summary>
    function IsListMember(ANode: TSyntaxNode; const ANames: TArray<string>): Boolean;
    /// <summary>Darf ANode ohne Auflösung als Verwendung gelten? Nur in der eigenen Datei: lokal in der Routine der
    /// Variable, beim Feld in einer Methode der eigenen Klasse (auch über Self).</summary>
    function IsAssumed(AFileIndex: Integer; ANode: TSyntaxNode): Boolean;
    /// <summary>Liegt ANode in einer Methode der eigenen Klasse, auch in einer lokalen Routine darin?</summary>
    function IsOwnMethod(ANode: TSyntaxNode): Boolean;
    /// <summary>Ist ANode die Liste (Yes), sicher etwas anderes (No) oder nicht entscheidbar (Unknown)?</summary>
    function Matches(AFileIndex: Integer; ANode: TSyntaxNode): TGenericListMatch;
    /// <summary>Ist ANode (X.Name) ein Mitglied eines anderen bekannten Typs als der eigenen Klasse und ihrer
    /// Nachfahren?</summary>
    function IsOtherMember(ASource: TGenericListSource; ANode: TSyntaxNode): Boolean;
    /// <summary>Scheitert mit dem Grund "nicht unterstützte Verwendung" an AUse.</summary>
    procedure FailUse(AUse: TSyntaxNode);
    /// <summary>Ordnet die Verwendung AUse nach ihrem Elternknoten ein (Zuweisung, Mitglied, Index, for-in, Aufruf,
    /// Vergleich mit nil); alles andere oder with lässt die Umwandlung scheitern.</summary>
    procedure ClassifyUse(AFileIndex: Integer; AUse: TSyntaxNode);
    /// <summary>L[I]: Schreiben merkt das Element, Lesen braucht einen Cast; ohne Standard-Property Items scheitert
    /// es.</summary>
    procedure ClassifyIndex(AFileIndex: Integer; AUse, AIndex: TSyntaxNode);
    /// <summary>for V in L: nur als Sammlung der Schleife erlaubt, sonst Fehlschlag.</summary>
    procedure ClassifyForIn(AFileIndex: Integer; AUse, ALoop: TSyntaxNode);
    /// <summary>Als Argument nur an FreeAndNil oder Assigned erlaubt; jede andere Weitergabe lässt die Umwandlung
    /// scheitern.</summary>
    procedure ClassifyCall(AFileIndex: Integer; AUse, ACall: TSyntaxNode);
    /// <summary>Grund, warum das Mitglied AMember in der generischen Klasse fehlt; '' wenn es eine Entsprechung
    /// hat.</summary>
    function MemberProblem(AMember: TSyntaxNode): string;
    /// <summary>Benennt das Mitglied AMember um, wo die generische Klasse anders heißt (Push zu Enqueue), und streicht
    /// die Klammern von Count().</summary>
    procedure RewriteMember(ASource: TGenericListSource; AMember, ACall: TSyntaxNode);
    /// <summary>L.Mitglied: scheitert ohne Entsprechung, schreibt es sonst um und merkt eingefügte Elemente; lesende
    /// Mitglieder brauchen einen Cast.</summary>
    procedure ClassifyMember(AFileIndex: Integer; AMember: TSyntaxNode);
    /// <summary>Ergebnis eines lesenden Mitglieds (Aufruf oder Items[I]): Schreiben auf Items[I] merkt das Element, ein
    /// verworfenes Ergebnis zählt nicht, sonst braucht das Lesen einen Cast.</summary>
    procedure ClassifyMemberRead(AFileIndex: Integer; AMember, ACall: TSyntaxNode);
    /// <summary>Lesen von ARead: verlangt einen Cast, der sich merken und entfernen lässt, oder eine harmlose Stelle;
    /// sonst Fehlschlag mit AWhat im Grund.</summary>
    procedure ClassifyRead(AFileIndex: Integer; ARead: TSyntaxNode; const AWhat: string);
    /// <summary>Steht um AOuter ein Cast T(...) oder ... as T? Dann wird er gemerkt und zum Entfernen
    /// vorgemerkt.</summary>
    function NoteCastRead(AFileIndex: Integer; ARead, AOuter: TSyntaxNode): Boolean;
    /// <summary>Ändert der genauere Typ an AOuter nichts (Vergleich mit nil, Assigned, TObject-Mitglied bei
    /// Objektlisten, Zuweisung an Pointer)?</summary>
    function IsHarmlessRead(ASource: TGenericListSource; AOuter: TSyntaxNode): Boolean;
    /// <summary>Ist ANode vom Typ Pointer?</summary>
    function IsPointerTarget(ASource: TGenericListSource; ANode: TSyntaxNode): Boolean;
    /// <summary>for V in L: gibt V den Elementtyp und prüft jede Verwendung von V wie ein Lesen der Liste.</summary>
    procedure ClassifyLoop(AFileIndex: Integer; ALoop: TSyntaxNode);
    /// <summary>Bereich, in dem V gilt: die Schleife bei Inline-Variable (Typangabe wird ersetzt), sonst die Routine,
    /// deren Deklaration von V umgeschrieben wird. nil mit Fehlschlag, wenn V dort nicht deklariert ist.</summary>
    function LoopScope(ASource: TGenericListSource; ALoop: TSyntaxNode): TSyntaxNode;
    /// <summary>Besucher, der VisitLoop für jeden Knoten im Bereich der Schleifenvariable ruft.</summary>
    function LoopVisitor(AFileIndex: Integer; ALoop: TSyntaxNode): TSyntaxNodeVisit;
    /// <summary>Prüft ANode im Bereich der Schleifenvariable: scheitert, wenn sie von einer weiteren Schleife genutzt
    /// oder zugewiesen wird; Lesen braucht einen Cast. False nach Fehlschlag.</summary>
    function VisitLoop(AFileIndex: Integer; ALoop, ANode: TSyntaxNode): Boolean;
    /// <summary>Merkt einen Cast auf ATypeText an der Zeile von ANode.</summary>
    procedure NoteCast(AFileIndex: Integer; const ATypeText: string; ANode: TSyntaxNode);
    /// <summary>Merkt das eingefügte Element AArgument mit seinem Typ für CheckElements.</summary>
    procedure NoteElement(AFileIndex: Integer; AArgument: TSyntaxNode);
    /// <summary>Typtext des Elements AArgument: 'nil', der Typ eines Casts, die Klasse vor .Create oder der aufgelöste
    /// Typ; '' wenn unbekannt.</summary>
    function ElementTypeOf(ASource: TGenericListSource; AArgument: TSyntaxNode): string;
    /// <summary>Typ von AValue über die Namensauflösung: der Typ des Symbols oder sein TypeName; '' wenn es nicht
    /// auflöst.</summary>
    function ResolvedTypeOf(ASource: TGenericListSource; AValue: TSyntaxNode): string;
  protected
    /// <summary>Verwendungen in der Datei AFileIndex einsammeln: in der eigenen Datei Name und Properties der Liste,
    /// in weiteren Units die ExternalNames.</summary>
    procedure CollectUses(AFileIndex: Integer);
  end;

implementation

uses
  Atlas.Common.Semantics.NameResolver,
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Semantics.LegacyListKinds,
  Atlas.Common.Semantics.GenericLists.Syntax,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxNodes;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TUsagesText = (TheUseOfInCannot, UnsupportedUseOfIn, IsPassedOnIn, IsInAWithStatement, IsPassedTo2,
    HasNoCounterpartInT, HasNoCounterpartInT2, IsReadWithoutACast, TheLoopVariableInIs, TheLoopVariableIsAlso,
    SomethingIsAssignedToThe);

const
  cTexts: array[TUsagesText] of TAtlasText = (
    (De: 'Die Verwendung von %s in %s (%s) ist nicht auflösbar'; En: 'The use of %s in %s (%s) cannot be resolved'),
    (De: 'Nicht unterstützte Verwendung von %s in %s'; En: 'Unsupported use of %s in %s'),
    (De: '%s wird in %s weitergegeben'; En: '%s is passed on in %s'),
    (De: '%s steht in %s in einer with-Anweisung'; En: '%s is in a with statement in %s'),
    (De: '%s wird in %s an %s übergeben'; En: '%0:s is passed to %2:s in %1:s'),
    (De: '%s hat in %s<T> kein Gegenstück (%s, %s)'; En: '%s has no counterpart in %s<T> (%s, %s)'),
    (De: '%s.%s hat in %s<T> kein Gegenstück (%s)'; En: '%s.%s has no counterpart in %s<T> (%s)'),
    (De: '%s wird in %s ohne Cast gelesen'; En: '%s is read without a cast in %s'),
    (De: 'Die Schleifenvariable %s in %s ist keine lokale Variable';
     En: 'The loop variable %s in %s is not a local variable'),
    (De: 'Die Schleifenvariable %s wird in %s auch anders benutzt';
     En: 'The loop variable %s is also used differently in %s'),
    (De: 'Der Schleifenvariable %s wird in %s etwas zugewiesen';
     En: 'Something is assigned to the loop variable %s in %s'));

{$SCOPEDENUMS OFF}

{ TGenericListUsages }

function TGenericListUsages.UseNames(AFileIndex: Integer): TArray<string>;
begin
  if AFileIndex = 0 then
  begin
    Result := TArray<string>.Create(FTarget.Name) + FProperties;
  end
  else
  begin
    Result := FExternalNames;
  end;
end;

function TGenericListUsages.UseVisitor(AFileIndex: Integer; const ANames: TArray<string>): TSyntaxNodeVisit;
var
  mNames: TArray<string>;
begin
  // Eigene Routine, damit die Methodenreferenz nur Self, den Index und die Namen einfängt.
  mNames := ANames;
  Result :=
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := VisitUse(AFileIndex, mNames, ANode);
    end;
end;

function TGenericListUsages.VisitUse(AFileIndex: Integer; const ANames: TArray<string>; ANode: TSyntaxNode): Boolean;
var
  mMatch: TGenericListMatch;
begin
  if Failed then
  begin
    Exit(False);
  end;
  if not IsCandidate(ANode, ANames) then
  begin
    Exit(True);
  end;
  mMatch := Matches(AFileIndex, ANode);
  if (mMatch = TGenericListMatch.Unknown) and not IsAssumed(AFileIndex, ANode) then
  begin
    Exit(Fail(cTexts[TUsagesText.TheUseOfInCannot].Fmt([ANode.Name,
      ExtractFileName(FFiles[AFileIndex].FileName), LineOf(ANode)])));
  end;
  // Die Kinder einer Verwendung (Self, A in A.FListe) sind keine weiteren Verwendungen.
  Result := mMatch = TGenericListMatch.No;
  if not Result then
  begin
    ClassifyUse(AFileIndex, ANode);
  end;
end;

function TGenericListUsages.IsCandidate(ANode: TSyntaxNode; const ANames: TArray<string>): Boolean;
begin
  Result := TGenericListSyntax.IsPlainName(ANode) and MatchText(ANode.Name, ANames) and
    not IsListMember(ANode, ANames);
end;

function TGenericListUsages.IsListMember(ANode: TSyntaxNode; const ANames: TArray<string>): Boolean;
begin
  // Mitglied der Liste selbst (L.Items, wenn eine Property der Klasse auch Items heißt).
  Result := (ANode.Kind = TSyntaxKind.MemberAccess) and (ANode.ChildCount = 1) and
    TGenericListSyntax.IsPlainName(ANode[0]) and MatchText(ANode[0].Name, ANames) and
    FKind.IsReadOrNeutral(ANode.Name);
end;

function TGenericListUsages.IsAssumed(AFileIndex: Integer; ANode: TSyntaxNode): Boolean;
var
  mIsSelfMember: Boolean;
begin
  // Ohne Index (Linter, Tests) in der eigenen Datei: lokale Variable der Routine bzw. Feld in einer Methode der
  // eigenen Klasse oder über Self.
  if AFileIndex <> 0 then
  begin
    Result := False;
  end
  else if FTarget.IsLocal then
  begin
    Result := (ANode.Kind = TSyntaxKind.Identifier) and FTarget.InScope(ANode);
  end
  else if FTarget.IsField then
  begin
    mIsSelfMember := (ANode.Kind = TSyntaxKind.MemberAccess) and (ANode.ChildCount = 1) and
      TGenericListSyntax.IsIdentifierNamed(ANode[0], 'Self');
    Result := ((ANode.Kind = TSyntaxKind.Identifier) or mIsSelfMember) and IsOwnMethod(ANode);
  end
  else
  begin
    Result := ANode.Kind = TSyntaxKind.Identifier;
  end;
end;

function TGenericListUsages.IsOwnMethod(ANode: TSyntaxNode): Boolean;
var
  mRoutine: TSyntaxNode;
begin
  // Bezeichner in einer Methode der eigenen Klasse (TKlasse.Methode), auch in einer lokalen Routine darin.
  mRoutine := TSyntaxNodes.Enclosing(ANode, [TSyntaxKind.RoutineDecl]);
  while mRoutine <> nil do
  begin
    if StartsText(TGenericListSyntax.LastName(FTarget.OwnerType) + '.', mRoutine.Name) then
    begin
      Exit(True);
    end;
    mRoutine := TSyntaxNodes.Enclosing(mRoutine, [TSyntaxKind.RoutineDecl]);
  end;
  Result := False;
end;

function TGenericListUsages.Matches(AFileIndex: Integer; ANode: TSyntaxNode): TGenericListMatch;
var
  mSource: TGenericListSource;
  mSymbol, mType: TResolvedSymbol;
  mTypeFound: Boolean;
begin
  mSource := FFiles[AFileIndex];
  if Resolves(mSource, ANode, mSymbol, mType, mTypeFound) and mSymbol.Found then
  begin
    Result := TGenericListMatch.No;
    if FTarget.Accepts(mSymbol, AFileIndex, ANode.Name) then
    begin
      Result := TGenericListMatch.Yes;
    end;
  end
  else if IsOtherMember(mSource, ANode) then
  begin
    Result := TGenericListMatch.No;
  end
  else
  begin
    Result := TGenericListMatch.Unknown;
  end;
end;

function TGenericListUsages.IsOtherMember(ASource: TGenericListSource; ANode: TSyntaxNode): Boolean;
var
  mSymbol, mType: TResolvedSymbol;
  mTypeFound: Boolean;
begin
  // X.Name mit bekanntem Typ von X, der nicht die eigene Klasse (oder ein Nachfahre) ist: ein anderes Mitglied.
  if not FTarget.IsField or (ANode.Kind <> TSyntaxKind.MemberAccess) or (ANode.ChildCount <> 1) then
  begin
    Exit(False);
  end;
  if not Resolves(ASource, ANode[0], mSymbol, mType, mTypeFound) or not mTypeFound then
  begin
    Exit(False);
  end;
  Result := not SameText(TGenericListSyntax.LastName(mType.Name), TGenericListSyntax.LastName(FTarget.OwnerType)) and
    FResolver.ResolveChain(ASource.Tree, ASource.FileName, [FTarget.OwnerType], ANode.StartOffset).Found and
    not FResolver.Queries.TypeDescendsFrom(ASource.Tree, ASource.FileName, ANode.StartOffset, mType.Name,
    FTarget.OwnerType);
end;

procedure TGenericListUsages.FailUse(AUse: TSyntaxNode);
begin
  Fail(cTexts[TUsagesText.UnsupportedUseOfIn].Fmt([FTarget.Name, LineOf(AUse)]));
end;

procedure TGenericListUsages.ClassifyUse(AFileIndex: Integer; AUse: TSyntaxNode);
var
  mParent: TSyntaxNode;
begin
  mParent := AUse.Parent;
  if mParent = nil then
  begin
    Exit;
  end;
  case mParent.Kind of
    TSyntaxKind.AssignStatement:
      if TGenericListSyntax.IsAssignTarget(AUse) then
      begin
        NoteCreation(AFileIndex, mParent[1]);
      end
      else
      begin
        Fail(cTexts[TUsagesText.IsPassedOnIn].Fmt([FTarget.Name, LineOf(AUse)]));
      end;
    TSyntaxKind.MemberAccess:
      if mParent[0] = AUse then
      begin
        ClassifyMember(AFileIndex, mParent);
      end
      else
      begin
        FailUse(AUse);
      end;
    TSyntaxKind.IndexAccess:
      ClassifyIndex(AFileIndex, AUse, mParent);
    TSyntaxKind.ForInStatement:
      ClassifyForIn(AFileIndex, AUse, mParent);
    TSyntaxKind.Call:
      ClassifyCall(AFileIndex, AUse, mParent);
    TSyntaxKind.BinaryExpr:
      if not TGenericListSyntax.IsNil(TGenericListSyntax.CompareOperand(mParent, AUse)) then
      begin
        FailUse(AUse);
      end;
    TSyntaxKind.WithStatement:
      Fail(cTexts[TUsagesText.IsInAWithStatement].Fmt([FTarget.Name, LineOf(AUse)]));
  else
    Fail(cTexts[TUsagesText.IsPassedOnIn].Fmt([FTarget.Name, LineOf(AUse)]));
  end;
end;

procedure TGenericListUsages.ClassifyIndex(AFileIndex: Integer; AUse, AIndex: TSyntaxNode);
begin
  if (AIndex[0] <> AUse) or not FKind.DefaultItems then
  begin
    FailUse(AUse);
  end
  else if TGenericListSyntax.IsAssignTarget(AIndex) then
  begin
    NoteElement(AFileIndex, AIndex.Parent[1]);
  end
  else
  begin
    ClassifyRead(AFileIndex, AIndex, FTarget.Name);
  end;
end;

procedure TGenericListUsages.ClassifyForIn(AFileIndex: Integer; AUse, ALoop: TSyntaxNode);
var
  mIndex: Integer;
begin
  // Die Sammlung ist das erste Kind, das keine Typangabe der Schleifenvariable ist.
  for mIndex := 0 to ALoop.ChildCount - 1 do
  begin
    if ALoop[mIndex].Kind = TSyntaxKind.TypeReference then
    begin
      Continue;
    end;
    if ALoop[mIndex] = AUse then
    begin
      ClassifyLoop(AFileIndex, ALoop);
      Exit;
    end;
    Break;
  end;
  FailUse(AUse);
end;

procedure TGenericListUsages.ClassifyCall(AFileIndex: Integer; AUse, ACall: TSyntaxNode);
begin
  if (ACall[0] <> AUse) and (TGenericListSyntax.IsIdentifierNamed(ACall[0], 'FreeAndNil') or
    TGenericListSyntax.IsIdentifierNamed(ACall[0], 'Assigned')) then
  begin
    Exit;
  end;
  Fail(cTexts[TUsagesText.IsPassedTo2].Fmt([FTarget.Name, LineOf(AUse), FFiles[AFileIndex].NodeText(ACall[0])]));
end;

function TGenericListUsages.MemberProblem(AMember: TSyntaxNode): string;
var
  mReason: string;
begin
  Result := '';
  if FKind.UnsupportedReason(AMember.Name, mReason) then
  begin
    Result := cTexts[TUsagesText.HasNoCounterpartInT].Fmt([mReason, FKind.GenericName, FTarget.Name,
      LineOf(AMember)]);
  end
  else if not FKind.IsKnown(AMember.Name) then
  begin
    Result := cTexts[TUsagesText.HasNoCounterpartInT2].Fmt([FTarget.Name, AMember.Name, FKind.GenericName,
      LineOf(AMember)]);
  end;
end;

procedure TGenericListUsages.RewriteMember(ASource: TGenericListSource; AMember, ACall: TSyntaxNode);
var
  mNewName: string;
  mLength: Integer;
begin
  // Umbenennen: der Name ist das letzte Wort des MemberAccess (L.Push → L.Enqueue).
  mLength := Length(AMember.Name);
  if FKind.RenameOf(AMember.Name, mNewName) and (AMember.EndPos.Character >= mLength) then
  begin
    ASource.AddEdit(TTextPosition.Create(AMember.EndPos.Line, AMember.EndPos.Character - mLength), AMember.EndPos,
      mNewName);
  end;
  // Count ist in TOrderedList (Contnrs) eine Funktion, generisch eine Property: Count() ohne Klammern.
  if (ACall <> nil) and (ACall.ChildCount = 1) and SameText(AMember.Name, 'Count') then
  begin
    ASource.AddEdit(AMember.EndPos, ACall.EndPos, '');
  end;
end;

procedure TGenericListUsages.ClassifyMember(AFileIndex: Integer; AMember: TSyntaxNode);
var
  mCall: TSyntaxNode;
  mProblem: string;
  mPosition: Integer;
begin
  mProblem := MemberProblem(AMember);
  if mProblem <> '' then
  begin
    Fail(mProblem);
    Exit;
  end;
  mCall := nil;
  if (AMember.Parent <> nil) and (AMember.Parent.Kind = TSyntaxKind.Call) and (AMember.Parent[0] = AMember) then
  begin
    mCall := AMember.Parent;
  end;
  RewriteMember(FFiles[AFileIndex], AMember, mCall);
  if FKind.ElementArgument(AMember.Name, mPosition) and (mCall <> nil) and (mCall.ChildCount > mPosition + 1) then
  begin
    NoteElement(AFileIndex, mCall[mPosition + 1]);
  end;
  if FKind.IsRead(AMember.Name) then
  begin
    ClassifyMemberRead(AFileIndex, AMember, mCall);
  end;
end;

procedure TGenericListUsages.ClassifyMemberRead(AFileIndex: Integer; AMember, ACall: TSyntaxNode);
var
  mRead, mParent: TSyntaxNode;
begin
  mRead := AMember;
  mParent := AMember.Parent;
  if ACall <> nil then
  begin
    mRead := ACall;
  end
  else if (mParent <> nil) and (mParent.Kind = TSyntaxKind.IndexAccess) and (mParent[0] = AMember) then
  begin
    mRead := mParent;
    // L.Items[I] := X
    if TGenericListSyntax.IsAssignTarget(mRead) then
    begin
      NoteElement(AFileIndex, mRead.Parent[1]);
      Exit;
    end;
  end;
  // Ergebnis verworfen: L.Pop; bzw. L.Extract(X);
  if (mRead.Parent = nil) or (mRead.Parent.Kind <> TSyntaxKind.CallStatement) then
  begin
    ClassifyRead(AFileIndex, mRead, FTarget.Name);
  end;
end;

procedure TGenericListUsages.ClassifyRead(AFileIndex: Integer; ARead: TSyntaxNode; const AWhat: string);
var
  mOuter: TSyntaxNode;
begin
  mOuter := TSyntaxNodes.OuterParens(ARead);
  if (mOuter.Parent <> nil) and not NoteCastRead(AFileIndex, ARead, mOuter) and
    not IsHarmlessRead(FFiles[AFileIndex], mOuter) then
  begin
    Fail(cTexts[TUsagesText.IsReadWithoutACast].Fmt([AWhat, LineOf(ARead)]));
  end;
end;

function TGenericListUsages.NoteCastRead(AFileIndex: Integer; ARead, AOuter: TSyntaxNode): Boolean;
var
  mSource: TGenericListSource;
  mParent: TSyntaxNode;
  mTypeText: string;
begin
  mSource := FFiles[AFileIndex];
  mParent := AOuter.Parent;
  // T(L[I])
  if TGenericListSyntax.IsSingleArgumentCall(mParent) and (mParent[1] = AOuter) and
    IsTypeCast(mSource, mParent, mTypeText) then
  begin
    NoteCast(AFileIndex, mTypeText, mParent);
    mSource.RemoveCast(mParent, ARead);
    Exit(True);
  end;
  // L[I] as T, auch (L[I] as T).X: dann fallen die Klammern mit weg.
  Result := TGenericListSyntax.IsAsCast(mParent) and (mParent[0] = AOuter);
  if Result then
  begin
    NoteCast(AFileIndex, mSource.NodeText(mParent[1]), mParent);
    mSource.RemoveCast(TSyntaxNodes.OuterParens(mParent), ARead);
  end;
end;

function TGenericListUsages.IsHarmlessRead(ASource: TGenericListSource; AOuter: TSyntaxNode): Boolean;
var
  mParent: TSyntaxNode;
begin
  // Ohne Cast nur, wo der genauere Typ nichts ändert: Vergleich mit nil, Assigned, TObject-Mitglieder an Objekten,
  // Zuweisung an einen Pointer.
  mParent := AOuter.Parent;
  case mParent.Kind of
    TSyntaxKind.BinaryExpr:
      Result := TGenericListSyntax.IsNil(TGenericListSyntax.CompareOperand(mParent, AOuter));
    TSyntaxKind.Call:
      Result := (mParent.ChildCount = 2) and TGenericListSyntax.IsIdentifierNamed(mParent[0], 'Assigned');
    TSyntaxKind.MemberAccess:
      Result := FKind.ClassOnly and TGenericListNames.IsObjectMember(mParent.Name);
    TSyntaxKind.AssignStatement:
      Result := (mParent.ChildCount = 2) and (mParent[1] = AOuter) and IsPointerTarget(ASource, mParent[0]);
  else
    Result := False;
  end;
end;

function TGenericListUsages.IsPointerTarget(ASource: TGenericListSource; ANode: TSyntaxNode): Boolean;
var
  mSymbol, mType: TResolvedSymbol;
  mTypeFound: Boolean;
begin
  Result := Resolves(ASource, ANode, mSymbol, mType, mTypeFound) and mTypeFound and SameText(mType.Name, 'Pointer');
end;

procedure TGenericListUsages.ClassifyLoop(AFileIndex: Integer; ALoop: TSyntaxNode);
var
  mScope: TSyntaxNode;
begin
  // for V in L do: V bekommt den Typ T, Casts auf V entfallen.
  mScope := LoopScope(FFiles[AFileIndex], ALoop);
  if mScope <> nil then
  begin
    mScope.Walk(LoopVisitor(AFileIndex, ALoop));
  end;
end;

function TGenericListUsages.LoopScope(ASource: TGenericListSource; ALoop: TSyntaxNode): TSyntaxNode;
var
  mTypeRef, mDeclaration: TSyntaxNode;
begin
  // for var V: TPosition in L bzw. for var V in L: die Schleife; for V in L: die Routine mit der Variable V.
  Result := ALoop;
  mTypeRef := ALoop.FindChild(TSyntaxKind.TypeReference);
  if mTypeRef <> nil then
  begin
    ASource.AddEdit(mTypeRef.StartPos, mTypeRef.EndPos, cItemPlaceholder);
    Exit;
  end;
  if TGenericListSyntax.HasInlineVar(ASource.Tree, ALoop) then
  begin
    Exit;
  end;
  Result := TSyntaxNodes.Enclosing(ALoop, [TSyntaxKind.RoutineDecl]);
  mDeclaration := nil;
  if Result <> nil then
  begin
    mDeclaration := TGenericListSyntax.LocalDeclaration(Result, ALoop.Name);
  end;
  if mDeclaration = nil then
  begin
    Fail(cTexts[TUsagesText.TheLoopVariableInIs].Fmt([ALoop.Name, LineOf(ALoop)]));
    Exit(nil);
  end;
  RetypeDeclaration(ASource, mDeclaration, ALoop.Name, cItemPlaceholder, False);
end;

function TGenericListUsages.LoopVisitor(AFileIndex: Integer; ALoop: TSyntaxNode): TSyntaxNodeVisit;
begin
  Result :=
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := VisitLoop(AFileIndex, ALoop, ANode);
    end;
end;

function TGenericListUsages.VisitLoop(AFileIndex: Integer; ALoop, ANode: TSyntaxNode): Boolean;
begin
  if Failed then
  begin
    Exit(False);
  end;
  if (ANode.Kind in [TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement]) and (ANode <> ALoop) and
    SameText(ANode.Name, ALoop.Name) then
  begin
    Exit(Fail(cTexts[TUsagesText.TheLoopVariableIsAlso].Fmt([ALoop.Name, LineOf(ANode)])));
  end;
  if TGenericListSyntax.IsIdentifierNamed(ANode, ALoop.Name) then
  begin
    if TGenericListSyntax.IsAssignTarget(TSyntaxNodes.OuterParens(ANode)) then
    begin
      Exit(Fail(cTexts[TUsagesText.SomethingIsAssignedToThe].Fmt([ALoop.Name, LineOf(ANode)])));
    end;
    ClassifyRead(AFileIndex, ANode, ALoop.Name);
  end;
  Result := True;
end;

procedure TGenericListUsages.NoteCast(AFileIndex: Integer; const ATypeText: string; ANode: TSyntaxNode);
var
  mCast: TGenericListCast;
begin
  mCast.FileIndex := AFileIndex;
  mCast.TypeText := ATypeText;
  mCast.Line := ANode.StartPos.Line;
  FCasts := FCasts + [mCast];
end;

procedure TGenericListUsages.NoteElement(AFileIndex: Integer; AArgument: TSyntaxNode);
var
  mElement: TGenericListElement;
begin
  mElement.FileIndex := AFileIndex;
  mElement.Node := AArgument;
  mElement.TypeName := ElementTypeOf(FFiles[AFileIndex], AArgument);
  FElements := FElements + [mElement];
end;

function TGenericListUsages.ElementTypeOf(ASource: TGenericListSource; AArgument: TSyntaxNode): string;
var
  mValue, mBase: TSyntaxNode;
  mCastType: string;
begin
  mValue := TSyntaxNodes.Unparen(AArgument);
  mBase := mValue;
  if (mBase.Kind = TSyntaxKind.Call) and (mBase.ChildCount > 0) then
  begin
    mBase := mBase[0];
  end;
  if TGenericListSyntax.IsNil(mValue) then
  begin
    Result := 'nil';
  end
  else if IsTypeCast(ASource, mValue, mCastType) then
  begin
    Result := mCastType;
  end
  else if TGenericListSyntax.IsAsCast(mValue) then
  begin
    Result := ASource.NodeText(mValue[1]);
  end
  else if (mBase.Kind = TSyntaxKind.MemberAccess) and StartsText('Create', mBase.Name) and (mBase.ChildCount = 1) and
    TGenericListSyntax.IsPlainName(mBase[0]) then
  begin
    // TKlasse.Create(…): der Typ steht davor. Ist es kein Typ, gilt er beim Prüfen der Elemente als unbekannt.
    Result := ASource.NodeText(mBase[0]);
  end
  else
  begin
    Result := ResolvedTypeOf(ASource, mValue);
  end;
end;

function TGenericListUsages.ResolvedTypeOf(ASource: TGenericListSource; AValue: TSyntaxNode): string;
var
  mSymbol, mType: TResolvedSymbol;
  mTypeFound: Boolean;
begin
  Result := '';
  if not Resolves(ASource, AValue, mSymbol, mType, mTypeFound) then
  begin
    Exit;
  end;
  if mTypeFound then
  begin
    Result := mType.Name;
  end
  else
  begin
    Result := mSymbol.TypeName;
  end;
end;

procedure TGenericListUsages.CollectUses(AFileIndex: Integer);
begin
  FFiles[AFileIndex].Tree.Root.Walk(UseVisitor(AFileIndex, UseNames(AFileIndex)));
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Semantics.GenericLists.Usages', cTexts);

end.
