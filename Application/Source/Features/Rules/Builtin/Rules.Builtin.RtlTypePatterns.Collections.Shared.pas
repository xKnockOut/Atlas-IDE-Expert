unit Rules.Builtin.RtlTypePatterns.Collections.Shared;

// Gemeinsame Teile der Regeln aus Rules.Builtin.RtlTypePatterns.Collections (#3096).

interface

uses
  Rules.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxNodes;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TRtlTypePatternsCollectionsText = (UnsortedTitle, AddSorted, UseIndexOf, FindUnsorted, DuplicatesUnsorted,
    DictionaryTitle, ToTryGetValue, KeyNotChecked, DelimiterTitle, InsertStrict, Delimiter);

const
  cTexts: array[TRtlTypePatternsCollectionsText] of TAtlasText = (
    (De: 'Find oder Duplicates auf einer unsortierten TStringList';
     En: 'Find or Duplicates on an unsorted TStringList'),
    (De: 'Sorted := True nach dem Erzeugen ergänzen'; En: 'Add Sorted := True after creation'),
    (De: 'IndexOf statt Find verwenden'; En: 'Use IndexOf instead of Find'),
    (De: 'Find setzt eine sortierte Liste voraus; %s ist nicht sortiert.';
     En: 'Find requires a sorted list; %s is not sorted.'),
    (De: 'Duplicates wirkt nur bei sortierten Listen; %s ist nicht sortiert.';
     En: 'Duplicates works only on sorted lists; %s is not sorted.'),
    (De: 'Dictionary-Zugriff ohne Prüfung des Schlüssels'; En: 'Dictionary access without checking the key'),
    (De: 'In TryGetValue umschreiben'; En: 'Rewrite as TryGetValue'),
    (De: 'Schlüssel wird nicht geprüft; fehlt er, löst der Zugriff EListError aus.';
     En: 'Key is not checked; if it is missing, the access raises EListError.'),
    (De: 'DelimitedText ohne StrictDelimiter'; En: 'DelimitedText without StrictDelimiter'),
    (De: 'StrictDelimiter := True; einfügen'; En: 'Insert StrictDelimiter := True;'),
    (De: 'Ohne StrictDelimiter trennt DelimitedText auch an Leerzeichen: ''Max Muster'' wird zu zwei Einträgen.';
     En: 'Without StrictDelimiter, DelimitedText also splits at spaces: ''John Doe'' becomes two entries.'));

{$SCOPEDENUMS OFF}

type
  TDeclarationKinds = set of TSyntaxKind;

/// <summary>Deklariert ARoutine (ohne eingebettete Routinen, die eigene Variablen haben) AName als eines der
/// Elemente AKinds?</summary>
function RoutineDeclares(ARoutine: TSyntaxNode; const AName: string; const AKinds: TDeclarationKinds): Boolean;

/// <summary>Erstes Kind von ANode, das AOffset enthält; nil ohne.</summary>
function ChildAt(ANode: TSyntaxNode; AOffset: Integer): TSyntaxNode;

/// <summary>Innerster Knoten der Art AKind unter ANode, der AOffset enthält; nil ohne.</summary>
function InnermostAt(ANode: TSyntaxNode; AOffset: Integer; AKind: TSyntaxKind): TSyntaxNode;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.TokenCursor,
  Rules.ManagedTypes,
  Rules.Builtin.RtlTypePatterns.Tokens,
  Atlas.Common.Findings.Contract;

/// <summary>Deklariert ARoutine (ohne eingebettete Routinen, die eigene Variablen haben) AName als eines der
/// Elemente AKinds?</summary>
function RoutineDeclares(ARoutine: TSyntaxNode; const AName: string; const AKinds: TDeclarationKinds): Boolean;
var
  mPending: TStack<TSyntaxNode>;
  mNode, mChild: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht); mPending hält die Knoten, deren Kinder noch zu prüfen sind.
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoutine);
    while not Result and (mPending.Count > 0) do
    begin
      mNode := mPending.Pop;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mChild := mNode[mIndex];
        if mChild.Kind <> TSyntaxKind.RoutineDecl then
        begin
          Result := Result or ((mChild.Kind in AKinds) and ListsName(mChild.Name, AName));
          mPending.Push(mChild);
        end;
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Erstes Kind von ANode, das AOffset enthält; nil ohne.</summary>
function ChildAt(ANode: TSyntaxNode; AOffset: Integer): TSyntaxNode;
var
  mIndex: Integer;
begin
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    if (AOffset >= ANode[mIndex].StartOffset) and (AOffset < ANode[mIndex].EndOffset) then
    begin
      Exit(ANode[mIndex]);
    end;
  end;
  Result := nil;
end;

/// <summary>Innerster Knoten der Art AKind unter ANode, der AOffset enthält; nil ohne.</summary>
function InnermostAt(ANode: TSyntaxNode; AOffset: Integer; AKind: TSyntaxKind): TSyntaxNode;
var
  mNode: TSyntaxNode;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): je Ebene in das Kind, das AOffset enthält.
  Result := nil;
  mNode := ChildAt(ANode, AOffset);
  while mNode <> nil do
  begin
    if mNode.Kind = AKind then
    begin
      Result := mNode;
    end;
    mNode := ChildAt(mNode, AOffset);
  end;
end;

end.
