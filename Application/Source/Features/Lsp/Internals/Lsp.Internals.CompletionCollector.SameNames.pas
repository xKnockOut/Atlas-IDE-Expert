/// <summary>Gleichnamige Bezeichner aus anderen Units (#475) für den Sammler der Vervollständigung: die aktive Variante
/// aus den uses und die übrigen direkt dahinter.</summary>
/// <remarks>
/// Gleichnamige Bezeichner aus anderen Units (#475) für den Sammler der Vervollständigung: die aktive Variante aus
/// den uses und die übrigen Varianten direkt dahinter.</remarks>
unit Lsp.Internals.CompletionCollector.SameNames;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Documents.Contract,
  Lsp.Internals.CompletionCollector.Shared;

type
  TSameNameVariant = record
    Active: Integer;
    UnitInfo: TUnitIndex;
    Symbol: TIndexSymbol;
  end;

  /// <summary>Gleichnamige Bezeichner aus anderen Units (#475) für AddSameNameVariants.</summary>
  TSameNameScan = record
    Collector: TCompletionCollectorCore;
    // Je Name groß geschrieben die Position der aktiven Variante in der Liste.
    Active: TDictionary<string, Integer>;
    Variants: TList<TSameNameVariant>;
    // Je Position der aktiven Variante: Units weiterer Varianten und ausgeblendete (FMX).
    Units, Hidden: TArray<TArray<string>>;
    Own: string;
    // Hinzugefügte Varianten, für ihre Reihenfolge.
    Count: Integer;
    /// <summary>Aktiv ist, was die Namensauflösung aus den uses brachte (letzte Unit gewinnt).</summary>
    procedure FindActive;
    /// <summary>Varianten der aktiven Namen aus dem Namensindex.</summary>
    procedure Collect;
    /// <summary>True, wenn AVariant nicht in die Liste kommt: nicht verfügbar, aus der eigenen Unit oder aus der Unit
    /// der aktiven Variante.</summary>
    function Skips(const AVariant: TSameNameVariant): Boolean;
    /// <summary>Nimmt AVariant als Eintrag auf, wenn Skips sie nicht ausschließt und FMX-Units erlaubt sind
    /// (Einstellung showFmx).</summary>
    procedure Take(const AVariant: TSameNameVariant);
    /// <summary>Die aktive Variante nennt alle Units, die den Namen deklarieren.</summary>
    procedure MarkActive;
    /// <summary>AVariant direkt hinter ihrer aktiven Variante.</summary>
    procedure AddVariant(const AVariant: TSameNameVariant; const AUsed: TArray<string>; const ARange: TTextRange);
    /// <summary>Die übrigen behalten ihre Reihenfolge, mit Platz für die Varianten dahinter.</summary>
    procedure Spread;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Completion.Contract,
  Atlas.Common.Index.NameIndex,
  Atlas.Common.Pascal.UsesEdits,
  Atlas.Common.Pascal.UsesClauses,
  Lsp.Internals.CompletionSameNames,
  Atlas.Common.Completion.SymbolKinds;

const
  /// <summary>Platz für Varianten in der Reihenfolge hinter jedem Eintrag.</summary>
  cVariantSlots = 1000;

{ TSameNameScan }

procedure TSameNameScan.FindActive;
var
  mIndex: Integer;
  mItem: TCompletionItem;
begin
  for mIndex := 0 to Collector.Items.Count - 1 do
  begin
    mItem := Collector.Items[mIndex].Item;
    if (mItem.Scope = 5) and (mItem.UnitName <> '') and (mItem.Action = '') and not mItem.Unavailable and
      (mItem.Conversion = '') then
    begin
      Active.AddOrSetValue(UpperCase(mItem.Name), mIndex);
    end;
  end;
end;

procedure TSameNameScan.Collect;
var
  mNames: TImportNameIndex;
  mEntry: TImportNameEntry;
  mQueryMask: UInt64;
  mVariant: TSameNameVariant;
begin
  mNames := TImportNames.Current(Collector.Request.Index);
  mQueryMask := TImportNameIndex.MaskOf(Collector.Context.Prefix);
  for mEntry in mNames.Entries do
  begin
    if not TImportNameIndex.MayMatch(mEntry.Mask, mQueryMask) then
    begin
      Continue;
    end;
    mVariant.Symbol := mNames.Units[mEntry.UnitPos].Symbols[mEntry.SymbolPos];
    if Active.TryGetValue(UpperCase(mVariant.Symbol.Name), mVariant.Active) then
    begin
      mVariant.UnitInfo := mNames.Units[mEntry.UnitPos];
      Take(mVariant);
    end;
  end;
end;

function TSameNameScan.Skips(const AVariant: TSameNameVariant): Boolean;
begin
  Result := AVariant.Symbol.Unavailable or SameText(AVariant.UnitInfo.UnitName, Own) or
    SameText(AVariant.UnitInfo.UnitName, Collector.Items[AVariant.Active].Item.UnitName) or
    MatchText(AVariant.UnitInfo.UnitName, Units[AVariant.Active]) or
    not KindAllowed(Collector, AVariant.Symbol.Kind) or
    // Units anderer Plattformen im VCL-Projekt (#3503); FMX-Varianten regelt completion.showFmxUnits.
    not (Collector.UnitFits(AVariant.UnitInfo.UnitName) or TCompletionSameNames.IsFmx(AVariant.UnitInfo.UnitName)) or
    (AVariant.UnitInfo.Library_ and not Collector.LibraryUnitUsable(AVariant.UnitInfo.UnitName));
end;

procedure TSameNameScan.Take(const AVariant: TSameNameVariant);
var
  mText: string;
begin
  if Skips(AVariant) then
  begin
    Exit;
  end;
  if TCompletionSameNames.IsFmx(AVariant.UnitInfo.UnitName) and not Collector.Request.Settings.ShowFmxUnits then
  begin
    mText := AVariant.UnitInfo.UnitName + '.' + AVariant.Symbol.Name;
    if not MatchText(mText, Hidden[AVariant.Active]) then
    begin
      Hidden[AVariant.Active] := Hidden[AVariant.Active] + [mText];
    end;
    Exit;
  end;
  Units[AVariant.Active] := Units[AVariant.Active] + [AVariant.UnitInfo.UnitName];
  Variants.Add(AVariant);
end;

procedure TSameNameScan.MarkActive;
var
  mIndex: Integer;
  mScored: TScoredItem;
begin
  for mIndex := 0 to Collector.Items.Count - 1 do
  begin
    if (Length(Units[mIndex]) > 0) or (Length(Hidden[mIndex]) > 0) then
    begin
      mScored := Collector.Items[mIndex];
      mScored.Item.SameNameActive := True;
      mScored.Item.SameNameUnits := [mScored.Item.UnitName] + Units[mIndex];
      mScored.Item.SameNameHidden := Hidden[mIndex];
      Collector.Items[mIndex] := mScored;
    end;
  end;
end;

/// <summary>Einfügeart für AVariant (aktiv aus Unit AKey) und die Änderungen dazu: uses umstellen oder ergänzen.
/// False, wenn der uses-Eintrag nicht geht.</summary>
function VariantEdits(ACollector: TCompletionCollectorCore; const AVariant: TSameNameVariant; const AKey: string;
  const AUsed: TArray<string>; out AMode: string; out AEdits: TArray<TTextEdit>): Boolean;
var
  mIsUsed, mMovable: Boolean;
  mMoved: TArray<TTextEdit>;
  mEdit: TTextEdit;
begin
  mIsUsed := TPascalUses.IsUsed(AUsed, AVariant.UnitInfo.UnitName, ACollector.Request.Resolver.Namespaces);
  mMovable := mIsUsed and TCompletionSameNames.MoveToEnd(ACollector.Request.Tree.Tokens,
    AVariant.UnitInfo.UnitName, AKey, ACollector.Request.Resolver.Namespaces, mMoved);
  AMode := TCompletionSameNames.InsertMode(ACollector.Request.Settings.SameNameInsert, mIsUsed, mMovable);
  AEdits := nil;
  Result := True;
  if AMode = TCompletionSameNames.cInsertMove then
  begin
    AEdits := mMoved;
  end
  else if (AMode = TCompletionSameNames.cInsertAdd) or (AMode = TCompletionSameNames.cInsertPrefixAdd) then
  begin
    Result := TPascalUsesEdits.AddUnit(ACollector.Request.Tree.Tokens, ACollector.Context.Offset,
      AVariant.UnitInfo.UnitName, ACollector.Request.LineBreak, mEdit);
    if Result then
    begin
      AEdits := [mEdit];
    end;
  end;
end;

/// <summary>Symbol zum Eintrag von AVariant: Merkmale und Quelle aus dem Index.</summary>
function VariantSymbol(const AVariant: TSameNameVariant): TResolvedSymbol;
begin
  Result := Default(TResolvedSymbol);
  Result.Kind := TResolvedKind.Symbol;
  Result.Name := AVariant.Symbol.Name;
  Result.UnitName := AVariant.UnitInfo.UnitName;
  Result.MinArgs := AVariant.Symbol.MinArgs;
  Result.MaxArgs := AVariant.Symbol.MaxArgs;
  Result.FileName := AVariant.UnitInfo.FileName;
  Result.SelectionRange.StartPos := AVariant.Symbol.SelectionRange.StartPos;
end;

procedure TSameNameScan.AddVariant(const AVariant: TSameNameVariant; const AUsed: TArray<string>;
  const ARange: TTextRange);
var
  mActive, mScored: TScoredItem;
  mMode: string;
  mEdits: TArray<TTextEdit>;
  mPosition: Integer;
begin
  mActive := Collector.Items[AVariant.Active];
  if not VariantEdits(Collector, AVariant, mActive.Item.UnitName, AUsed, mMode, mEdits) or
    not Collector.Add(AVariant.Symbol.Name, AVariant.UnitInfo.UnitName, CompletionKindOf(AVariant.Symbol.Kind), 0,
    VariantSymbol(AVariant), mEdits) then
  begin
    Exit;
  end;
  // Direkt hinter der aktiven Variante: gleiche Punktzahl, Reihenfolge gleich dahinter (siehe Spread).
  mPosition := Collector.Items.Count - 1;
  mScored := Collector.Items[mPosition];
  mScored.Score := mActive.Score;
  Inc(Count);
  mScored.Order := mActive.Order * cVariantSlots + Count;
  mScored.Item.SameNameOf := mActive.Item.UnitName;
  mScored.Item.SameNameInsert := mMode;
  mScored.Item.SameNameUnits := mActive.Item.SameNameUnits;
  mScored.Item.SameNameHidden := mActive.Item.SameNameHidden;
  if mScored.Item.FilterText = '' then
  begin
    mScored.Item.FilterText := AVariant.Symbol.Name;
  end;
  if (mMode = TCompletionSameNames.cInsertPrefix) or (mMode = TCompletionSameNames.cInsertPrefixAdd) then
  begin
    mScored.Item.HasTextEdit := True;
    mScored.Item.TextEdit := TTextEdit.Create(ARange, AVariant.UnitInfo.UnitName + '.' + AVariant.Symbol.Name);
  end;
  // Kein uses-Eintrag im Sinne von #180: Atlas soll die Edits nicht als „+ Unit“ zeigen.
  mScored.Item.Action := 'sameName';
  Collector.Items[mPosition] := mScored;
end;

procedure TSameNameScan.Spread;
var
  mIndex: Integer;
  mScored: TScoredItem;
begin
  if Count = 0 then
  begin
    Exit;
  end;
  for mIndex := 0 to Collector.Items.Count - 1 do
  begin
    if Collector.Items[mIndex].Item.SameNameOf = '' then
    begin
      mScored := Collector.Items[mIndex];
      mScored.Order := mScored.Order * cVariantSlots;
      Collector.Items[mIndex] := mScored;
    end;
  end;
end;

end.
