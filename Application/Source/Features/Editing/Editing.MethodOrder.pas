unit Editing.MethodOrder;

// Methodenrümpfe in Deklarationsreihenfolge (#660).
//
// Arrange ordnet alle Rümpfe der Unit: nach ihrem Typ (Reihenfolge der Typen
// in der Datei) und dort nach der Deklarationsreihenfolge, alternativ
// alphabetisch. Die Rümpfe tauschen nur untereinander die Plätze; freie
// Routinen, Rümpfe ohne Deklaration, {$REGION}-Klammern und alles zwischen
// den Rümpfen bleibt stehen. Kommentare direkt über einem Rumpf (ohne
// Leerzeile) wandern mit.
//
// Nicht verschoben ("bleibt") wird ein Rumpf,
//   - der in einer Region oder einem {$IF…}-Zweig liegt oder dessen Bereich
//     eine solche Klammer nur zur Hälfte enthält,
//   - der eine Zeile mit anderem Code teilt.
//
// Ein Rumpf wandert außerdem nie über eine Deklaration des implementation-Teils
// (Typ, Konstante, Variable, freie Routine), deren Namen er nennt: Die Unit
// übersetzt sonst nicht mehr. Er rückt dann nur so weit vor, wie es geht.
//
// PlaceNew setzt nur neue Rümpfe an ihre Stelle: hinter den Rumpf der
// zuletzt davor deklarierten Methode desselben Typs, sonst vor den der
// nächsten, sonst hinter den letzten Rumpf eines früheren bzw. vor den ersten
// eines späteren Typs. Neu ist ein Rumpf, dessen Kopfzeile im Text vorher
// (ABefore) nicht vorkam und der keinen dort schon vorhandenen Routinenkopf
// umschließt; so zählt ein halb getippter Rumpf, der den nächsten
// verschluckt, nicht als neu.
//
// Beide liefern eine Textänderung über den betroffenen Zeilenbereich und je
// Rumpf die Verschiebung in Rümpfen (negativ = nach oben).
//
// Grouped (#1836) ordnet je Typ: Lebenszyklus (class constructor, class
// destructor, constructor, destructor, AfterConstruction, BeforeDestruction),
// Getter und Setter als Paar in Reihenfolge der Properties, überschriebene,
// übrige; LifecycleFirst zieht den Lebenszyklus auch bei Declaration und
// Alphabetical vor. Der Kommentar über dem Abschnitt eines Typs ({ TKunde },
// Trennlinie, {$REGION 'TKunde'} … {$ENDREGION}, #1835) gehört zum Typ und
// steht danach vor seinem ersten Rumpf; eine solche Region hält ihre Rümpfe
// nicht fest. PlaceNew legt für einen Typ, dessen Rümpfe alle neu sind, den
// Kommentar in der eingestellten Form an bzw. bringt den der IDE in diese.
//
// Mit BlankLines (#1839) steht an den Grenzen der verschobenen Rümpfe und
// eingesetzten Kommentare genau eine Leerzeile (TBodySpacing).
//
// Review (Regel method-order, #1840) prüft je Typ, ob seine verschiebbaren
// Rümpfe untereinander in der Ordnung stehen und ob über ihnen ein
// Typkommentar steht, und liefert die Änderungen, die nur diesen Typ ordnen
// bzw. nur seinen Kommentar einfügen.

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TypeComments;

type
  {$SCOPEDENUMS ON}
  /// <summary>Ordnung der Rümpfe; Off schaltet Verschieben und Befehl ab (editor.methodPlacement).</summary>
  TMethodPlacement = (Off, Declaration, Alphabetical, Grouped);

  /// <summary>Warum ein Rumpf stehen bleibt.</summary>
  TMethodStayReason = (None, Region, Conditional, SharedLine);
  {$SCOPEDENUMS OFF}

  TMethodMove = record
    TypeName: string;
    Name: string;
    /// <summary>Zeile des Kopfs im Text vor der Änderung.</summary>
    Line: Integer;
    /// <summary>Zeile des Kopfs danach; bei stehen bleibenden Rümpfen -1.</summary>
    NewLine: Integer;
    /// <summary>Zeilen vom Kopf bis zum abschließenden end.</summary>
    Size: Integer;
    /// <summary>Verschiebung in Rümpfen; negativ = nach oben.</summary>
    Delta: Integer;
    /// <summary>Bleibt stehen (Grund in Reason).</summary>
    Fixed: Boolean;
    Reason: TMethodStayReason;
  end;

  /// <summary>Was das Ordnen außer der Ordnung braucht (#1834).</summary>
  TMethodOrderOptions = record
    Placement: TMethodPlacement;
    /// <summary>Lebenszyklus auch bei Declaration und Alphabetical zuerst.</summary>
    LifecycleFirst: Boolean;
    /// <summary>Form des Kommentars, den PlaceNew für Typen mit nur neuen Rümpfen anlegt; Off = keinen.</summary>
    TypeComment: TTypeCommentStyle;
    /// <summary>Breite der Trennlinie; 0 = Vorgabe.</summary>
    LineLength: Integer;
    /// <summary>Leerzeilen an den Grenzen verschobener Rümpfe angleichen (#1839).</summary>
    BlankLines: Boolean;
    /// <summary>Nur APlacement, ohne Vorziehen, ohne neuen Kommentar und ohne Angleichen der Leerzeilen.</summary>
    class function Create(APlacement: TMethodPlacement): TMethodOrderOptions; static;
  end;

  TMethodOrderResult = record
    Edits: TArray<TTextEdit>;
    /// <summary>Verschobene Rümpfe in der neuen Reihenfolge, danach die stehen bleibenden.</summary>
    Moves: TArray<TMethodMove>;
  end;

  /// <summary>Stand eines Typs für die Regel method-order (#1840).</summary>
  TMethodTypeReview = record
    TypeName: string;
    /// <summary>Typname im Kopf des ersten Rumpfs (nach Zeilen).</summary>
    NameRange: TTextRange;
    /// <summary>Ordnet nur die Rümpfe dieses Typs untereinander; nil = sie stehen schon in der Ordnung.</summary>
    OrderEdits: TArray<TTextEdit>;
    /// <summary>Fügt den fehlenden Typkommentar ein; nil = vorhanden oder TypeComment Off.</summary>
    CommentEdits: TArray<TTextEdit>;
    /// <summary>Zeile des einzufügenden Kommentars mit dem Typnamen, z. B. "{ TKunde }"; '' ohne.</summary>
    CommentText: string;
  end;

  TMethodOrder = class
  public
    /// <summary>Ordnet alle Rümpfe der Unit; ohne Edits, wenn alles passt oder APlacement Off ist.</summary>
    class function Arrange(ATree: TSyntaxTree; const AText: string;
      APlacement: TMethodPlacement): TMethodOrderResult; overload; static;
    class function Arrange(ATree: TSyntaxTree; const AText: string;
      const AOptions: TMethodOrderOptions): TMethodOrderResult; overload; static;
    /// <summary>Setzt die gegenüber ABefore neuen Rümpfe an ihre Stelle; ohne Edits, wenn keiner neu ist oder
    /// alle schon passen.</summary>
    class function PlaceNew(ATree: TSyntaxTree; const AText, ABefore: string;
      APlacement: TMethodPlacement): TMethodOrderResult; overload; static;
    class function PlaceNew(ATree: TSyntaxTree; const AText, ABefore: string;
      const AOptions: TMethodOrderOptions): TMethodOrderResult; overload; static;
    /// <summary>Je Typ mit Rümpfen (in der Reihenfolge des ersten Rumpfs), ob seine Rümpfe in der Ordnung
    /// stehen und ob ein Typkommentar fehlt (#1840); leer bei APlacement Off.</summary>
    class function Review(ATree: TSyntaxTree; const AText: string;
      const AOptions: TMethodOrderOptions): TArray<TMethodTypeReview>; static;
    /// <summary>off, declaration, alphabetical, grouped.</summary>
    class function PlacementName(APlacement: TMethodPlacement): string; static;
    /// <summary>Unbekannt: Declaration; leer: Grouped (Vorgabe seit #1836).</summary>
    class function PlacementOf(const AName: string): TMethodPlacement; static;
    /// <summary>'', region, ifdef, line.</summary>
    class function ReasonName(AReason: TMethodStayReason): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  System.Math,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.ClassBodies,
  Atlas.Common.Semantics.ClassCompletion,
  Atlas.Common.Pascal.BodySpacing,
  Editing.MethodOrder.Blocks,
  Editing.MethodOrder.Headers,
  Editing.MethodOrder.Arrangement,
  Editing.MethodOrder.Placement,
  Editing.MethodOrder.Review;


{ TMethodOrderOptions }

class function TMethodOrderOptions.Create(APlacement: TMethodPlacement): TMethodOrderOptions;
begin
  Result.Placement := APlacement;
  Result.LifecycleFirst := False;
  Result.TypeComment := TTypeCommentStyle.Off;
  Result.LineLength := 0;
  Result.BlankLines := False;
end;

{ TMethodOrder }

class function TMethodOrder.Arrange(ATree: TSyntaxTree; const AText: string;
  APlacement: TMethodPlacement): TMethodOrderResult;
begin
  Result := Arrange(ATree, AText, TMethodOrderOptions.Create(APlacement));
end;

class function TMethodOrder.PlaceNew(ATree: TSyntaxTree; const AText, ABefore: string;
  APlacement: TMethodPlacement): TMethodOrderResult;
begin
  Result := PlaceNew(ATree, AText, ABefore, TMethodOrderOptions.Create(APlacement));
end;

class function TMethodOrder.PlacementName(APlacement: TMethodPlacement): string;
begin
  case APlacement of
    TMethodPlacement.Off:
      Result := 'off';
    TMethodPlacement.Alphabetical:
      Result := 'alphabetical';
    TMethodPlacement.Grouped:
      Result := 'grouped';
  else
    Result := 'declaration';
  end;
end;

class function TMethodOrder.Arrange(ATree: TSyntaxTree; const AText: string;
  const AOptions: TMethodOrderOptions): TMethodOrderResult;
var
  mLines: TArray<string>;
  mBlocks: TBlocks;
  mHeaders: THeaders;
begin
  Result := Default(TMethodOrderResult);
  if (ATree = nil) or (AOptions.Placement = TMethodPlacement.Off) then
  begin
    Exit;
  end;
  mLines := TTextLines.SplitLines(AText);
  mBlocks := PreparedBlocks(ATree, AText, mLines, mHeaders);
  Result := ArrangeBlocks(mLines, mBlocks, mHeaders, AOptions, TTextLines.LineBreakOf(AText));
end;

class function TMethodOrder.PlacementOf(const AName: string): TMethodPlacement;
begin
  if SameText(AName, 'off') then
  begin
    Result := TMethodPlacement.Off;
  end
  else if SameText(AName, 'alphabetical') then
  begin
    Result := TMethodPlacement.Alphabetical;
  end
  else if (AName = '') or SameText(AName, 'grouped') then
  begin
    Result := TMethodPlacement.Grouped;
  end
  else
  begin
    Result := TMethodPlacement.Declaration;
  end;
end;
class function TMethodOrder.PlaceNew(ATree: TSyntaxTree; const AText, ABefore: string;
  const AOptions: TMethodOrderOptions): TMethodOrderResult;
var
  mPlacement: TNewPlacement;
  mBlocks: TBlocks;
  mHeaders: THeaders;
  mText: TOrderText;
  mEdit: TTextEdit;
begin
  Result := Default(TMethodOrderResult);
  if (ATree = nil) or (AOptions.Placement = TMethodPlacement.Off) then
  begin
    Exit;
  end;
  mPlacement := Default(TNewPlacement);
  mPlacement.Placement := AOptions;
  mPlacement.Lines := TTextLines.SplitLines(AText);
  mBlocks := PreparedBlocks(ATree, AText, mPlacement.Lines, mHeaders);
  mPlacement.Split(mBlocks, ABefore);
  if mPlacement.News = nil then
  begin
    Exit;
  end;
  FreshHeaders(ATree, mPlacement.Lines, mBlocks, mPlacement.News, AOptions, mHeaders);
  // Nur neue Rümpfe (erste Klasse der Unit): sie untereinander ordnen.
  if mPlacement.Existing = nil then
  begin
    Exit(ArrangeBlocks(mPlacement.Lines, mBlocks, mHeaders, AOptions, TTextLines.LineBreakOf(AText)));
  end;
  mPlacement.Anchor;
  mPlacement.KeepGroupsInPlace;
  mText := FinalText(mPlacement.Lines, mPlacement.NewText(mHeaders, mBlocks), mBlocks, AOptions);
  if TBodySpacing.LinesEdit(mPlacement.Lines, mText.Lines, TTextLines.LineBreakOf(AText), mEdit) then
  begin
    Result.Edits := [mEdit];
    Result.Moves := mPlacement.Moves(mText.Lines);
  end;
end;

class function TMethodOrder.Review(ATree: TSyntaxTree; const AText: string;
  const AOptions: TMethodOrderOptions): TArray<TMethodTypeReview>;
var
  mReview: TOrderReview;
  mDone: TDictionary<string, Boolean>;
  mBlock: TBlock;
begin
  Result := nil;
  if (ATree = nil) or (AOptions.Placement = TMethodPlacement.Off) then
  begin
    Exit;
  end;
  mReview := Default(TOrderReview);
  mReview.Options := AOptions;
  mReview.Lines := TTextLines.SplitLines(AText);
  mReview.LineBreak := TTextLines.LineBreakOf(AText);
  mReview.Blocks := PreparedBlocks(ATree, AText, mReview.Lines, mReview.Headers);
  mReview.Shapes := TTypeShapes.Create(TIndexExtractor.Extract(ATree, ''), mReview.Lines);
  mDone := TDictionary<string, Boolean>.Create;
  try
    for mBlock in mReview.Blocks do
    begin
      if mDone.ContainsKey(LowerCase(mBlock.TypeName)) then
      begin
        Continue;
      end;
      mDone.Add(LowerCase(mBlock.TypeName), True);
      Result := Result + [mReview.ReviewOf(mBlock.TypeName)];
    end;
  finally
    mDone.Free;
    mReview.Shapes.Free;
  end;
end;

class function TMethodOrder.ReasonName(AReason: TMethodStayReason): string;
begin
  case AReason of
    TMethodStayReason.Region:
      Result := 'region';
    TMethodStayReason.Conditional:
      Result := 'ifdef';
    TMethodStayReason.SharedLine:
      Result := 'line';
  else
    Result := '';
  end;
end;

end.