/// <summary>Gemeinsames von „Lokale Routine und Methode ineinander umwandeln“: Texte der Aktionen und Hilfen für
/// Herauslösen und Einbetten.</summary>
/// <remarks>
/// Gemeinsames von „Lokale Routine und Methode ineinander umwandeln“ (#663): die Texte der Aktionen in beiden
/// Sprachen und Hilfen, die Herauslösen und Einbetten beide brauchen.</remarks>
unit Editing.Internals.NestedRoutines.Shared;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.FlowSignatures,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Localization.Texts,
  Editing.Internals.RoutineParts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TNestedRoutinesText = (NoTree, NoLocalRoutine, UnsupportedForm, ClassNotInTheFile, ResultOfTheOuterRoutine,
    CallsTheOuterRoutine, UsesTheLocalRoutine, UsesTheLocalType, WritesTheConstant, HasNoType,
    AnAnonymousMethodCaptures, UnsupportedParameters, IsNotOnlyCalled, HeaderNotReadable,
    ClassDeclarationCannotBeExtended, ChangedCalls, LiesInTheLocalRoutine, NoRoutineOfTheImplementation, Overloaded,
    DeclarationMissing, NotPrivate, VirtualMessageOrOverloaded, UsedViaAnotherObject, NotExactlyOneCall,
    NotUsedAsACall, CallerIsNotARoutine, CallerIsNotAMethod, NoParametersPassedThrough, AMemberOfTheClass,
    BeginOfTheCallerIs, ChangedCalls1, RoutineWithoutBody, ANameHides, NewSignature, AlsoDeclaredElsewhere,
    AlreadyKnows, NameResult, NewLocalRoutineIn, Recursive, Hides, ConvertToPrivateMethod, ExtractFromRoutine,
    EmbedAsLocalRoutine, ConvertToLocalRoutine, RemovePassedThroughParameters);

const
  cTexts: array[TNestedRoutinesText] of TAtlasText = (
    (De: 'kein Baum'; En: 'no tree'),
    (De: 'keine lokale Routine'; En: 'no local routine'),
    (De: 'nicht unterstützte Form'; En: 'unsupported form'),
    (De: 'Klasse %s nicht in der Datei'; En: 'Class %s not in the file'),
    (De: 'Result der äußeren Routine'; En: 'Result of the outer routine'),
    (De: 'ruft die äußere Routine auf'; En: 'calls the outer routine'),
    (De: 'nutzt die lokale Routine '; En: 'uses the local routine '),
    (De: 'nutzt den lokalen Typ '; En: 'uses the local type '),
    (De: 'schreibt die Konstante '; En: 'writes the constant '),
    (De: ' hat keinen Typ'; En: ' has no type'),
    (De: 'eine anonyme Methode fängt %s ein'; En: 'an anonymous method captures %s'),
    (De: 'nicht unterstützte Parameter'; En: 'unsupported parameters'),
    (De: ' wird nicht nur aufgerufen'; En: ' is not only called'),
    (De: 'Kopf nicht lesbar'; En: 'header not readable'),
    (De: 'Klassendeklaration nicht erweiterbar'; En: 'class declaration cannot be extended'),
    (De: 'Geänderte Aufrufe: %d'; En: 'Changed calls: %d'),
    (De: '%s liegt in der lokalen Routine %s; erst diese umwandeln';
     En: '%s lies in the local routine %s; convert that one first'),
    (De: 'keine Routine der Implementierung'; En: 'no routine of the implementation'),
    (De: 'überladen'; En: 'overloaded'),
    (De: 'Deklaration fehlt'; En: 'declaration missing'),
    (De: 'nicht privat'; En: 'not private'),
    (De: 'virtuell, Botschaft oder überladen'; En: 'virtual, message or overloaded'),
    (De: 'über ein anderes Objekt benutzt'; En: 'used via another object'),
    (De: 'nicht genau ein Aufruf'; En: 'not exactly one call'),
    (De: 'nicht als Aufruf benutzt'; En: 'not used as a call'),
    (De: 'Aufrufer ist keine Routine der Implementierung'; En: 'caller is not a routine of the implementation'),
    (De: 'Aufrufer ist keine Methode derselben Art'; En: 'caller is not a method of the same kind'),
    (De: 'keine durchgereichten Parameter'; En: 'no parameters passed through'),
    (De: 'ein Mitglied der Klasse verdeckt '; En: 'a member of the class hides '),
    (De: 'begin des Aufrufers steht nicht am Zeilenanfang';
     En: 'begin of the caller is not at the beginning of the line'),
    (De: 'Geänderte Aufrufe: 1'; En: 'Changed calls: 1'),
    (De: 'Routine ohne Rumpf'; En: 'routine without body'),
    (De: 'ein Name verdeckt '; En: 'a name hides '),
    (De: 'Neue Signatur: %s'; En: 'New signature: %s'),
    (De: 'auch anderswo deklariert'; En: 'also declared elsewhere'),
    (De: ' kennt schon '; En: ' already knows '),
    (De: 'Name Result'; En: 'name Result'),
    (De: 'Neue lokale Routine in %s: %s'; En: 'New local routine in %s: %s'),
    (De: 'rekursiv'; En: 'recursive'),
    (De: ' verdeckt '; En: ' hides '),
    (De: 'In private Methode umwandeln'; En: 'Convert to private method'),
    (De: 'Aus Routine herauslösen'; En: 'Extract from routine'),
    (De: 'Als lokale Routine einbetten'; En: 'Embed as local routine'),
    (De: 'In lokale Routine umwandeln'; En: 'Convert to local routine'),
    (De: ' (durchgereichte Parameter entfernen)'; En: ' (remove passed-through parameters)'));

{$SCOPEDENUMS OFF}

type
  /// <summary>Ist der Typ ATypeName an AOffset ein Record oder Interface (dann const beim reinen Lesen)?</summary>
  TConstTypeFunc = reference to function(const ATypeName: string; AOffset: Integer): Boolean;

  TNestedRoutineLookup = record
    ConstType: TConstTypeFunc;
    /// <summary>Art der Argumente bekannter Aufrufe (var-Argumente schreiben).</summary>
    Flow: TFlowSignatureLookup;
    /// <summary>Ohne Namensauflösung: Aufrufe aus der Datei, Records und Interfaces unbekannt.</summary>
    class function FromTree(ATree: TSyntaxTree): TNestedRoutineLookup; static;
    /// <summary>Typen über AResolver für ATree der Datei AFileName (Baum festhalten, solange gebraucht).</summary>
    class function FromResolver(AResolver: TNameResolver; ATree: TSyntaxTree;
      const AFileName: string): TNestedRoutineLookup; static;
  end;

  /// <summary>Wo und womit eine Umwandlung arbeitet: Quelltext, Baum, Cursorstelle, Typauskunft und Stil.
  /// </summary>
  TNestedRoutineRequest = record
    Text: string;
    Tree: TSyntaxTree;
    Position: TTextPosition;
    Lookup: TNestedRoutineLookup;
    Style: TFormatStyle;
    /// <summary>Anfrage für die Routine an APosition in AText mit dem Syntaxbaum ATree (gehört dem Aufrufer),
    /// Namensauflösung ALookup und Stil AStyle.</summary>
    class function Create(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
      const ALookup: TNestedRoutineLookup; const AStyle: TFormatStyle): TNestedRoutineRequest; static;
  end;

/// <summary>Titel der Aktionen; die Fassade TNestedRoutines reicht sie weiter.</summary>
function ToMethodTitle: string;
/// <summary>Titel der Aktion „Aus Routine herauslösen“ (lokale Routine wird freie Routine) in der Sprache der
/// Oberfläche.</summary>
function ToUnitRoutineTitle: string;
/// <summary>Titel der Aktion, die eine private Methode als lokale Routine einbettet, in der Sprache der
/// Oberfläche.</summary>
function EmbedMethodTitle: string;
/// <summary>Titel der Aktion, die eine freie Routine in eine lokale Routine umwandelt, in der Sprache der
/// Oberfläche.</summary>
function EmbedRoutineTitle: string;
/// <summary>Zusatz zum Titel für die Variante, die durchgereichte Parameter entfernt, in der Sprache der
/// Oberfläche.</summary>
function PassThroughSuffix: string;

/// <summary>Hat der Kopf AHeader Parameter, die ParameterTexts nicht lesen konnte?</summary>
function UnreadableParameters(AHeader: TSyntaxNode; const AParameters: TArray<TParameterText>): Boolean;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract;

function ToMethodTitle: string;
begin
  Result := cTexts[TNestedRoutinesText.ConvertToPrivateMethod].Text;
end;

function ToUnitRoutineTitle: string;
begin
  Result := cTexts[TNestedRoutinesText.ExtractFromRoutine].Text;
end;

function EmbedMethodTitle: string;
begin
  Result := cTexts[TNestedRoutinesText.EmbedAsLocalRoutine].Text;
end;

function EmbedRoutineTitle: string;
begin
  Result := cTexts[TNestedRoutinesText.ConvertToLocalRoutine].Text;
end;

function PassThroughSuffix: string;
begin
  Result := cTexts[TNestedRoutinesText.RemovePassedThroughParameters].Text;
end;

{ TNestedRoutineLookup }

class function TNestedRoutineLookup.FromTree(ATree: TSyntaxTree): TNestedRoutineLookup;
begin
  Result.ConstType := nil;
  Result.Flow := nil;
  if (ATree <> nil) and (ATree.Root <> nil) then
  begin
    Result.Flow := TFlowSignatures.FromTree(ATree.Root);
  end;
end;

class function TNestedRoutineLookup.FromResolver(AResolver: TNameResolver; ATree: TSyntaxTree;
  const AFileName: string): TNestedRoutineLookup;
var
  mFileName: string;
begin
  Result := FromTree(ATree);
  mFileName := AFileName;
  Result.ConstType :=
    function(const ATypeName: string; AOffset: Integer): Boolean
    var
      Resolved: TResolvedSymbol;
      Base: string;
    begin
      Base := ATypeName;
      if Pos('<', Base) > 0 then
      begin
        Base := Copy(Base, 1, Pos('<', Base) - 1);
      end;
      Resolved := AResolver.ResolveChain(ATree, mFileName, Trim(Base).Split(['.']), AOffset);
      Result := Resolved.Found and Resolved.IsType and (Resolved.SymbolKind in [TIndexSymbolKind.RecordType,
        TIndexSymbolKind.ObjectType, TIndexSymbolKind.InterfaceType]);
    end;
end;

{ TNestedRoutineRequest }

class function TNestedRoutineRequest.Create(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
  const ALookup: TNestedRoutineLookup; const AStyle: TFormatStyle): TNestedRoutineRequest;
begin
  Result.Text := AText;
  Result.Tree := ATree;
  Result.Position := APosition;
  Result.Lookup := ALookup;
  Result.Style := AStyle;
end;

function UnreadableParameters(AHeader: TSyntaxNode; const AParameters: TArray<TParameterText>): Boolean;
var
  mParameters: TSyntaxNode;
begin
  mParameters := AHeader.FindChild(TSyntaxKind.Parameters);
  Result := (AParameters = nil) and (mParameters <> nil) and (mParameters.ChildCount > 0);
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.NestedRoutines', cTexts);

end.
