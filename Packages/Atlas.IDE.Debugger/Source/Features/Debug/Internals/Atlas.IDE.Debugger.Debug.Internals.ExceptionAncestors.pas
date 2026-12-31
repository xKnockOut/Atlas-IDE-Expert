/// <summary>Vorfahren einer Exception-Klasse laut Server, je Klasse gemerkt.</summary>
/// <remarks>
/// Regeln „mit Nachfahren“ (#838) brauchen die Vorfahren der Klasse. Atlas fragt sie beim Server (workspace/symbol,
/// dann typeHierarchy/supertypes) und merkt sie je Klasse bis Clear, auch ein leeres Ergebnis. Ohne Server oder ohne
/// die Klasse im Index bleibt die Liste leer; dann passt nur die Klasse selbst. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.ExceptionAncestors;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

type
  /// <summary>Gefragte Klassen und ihre Vorfahren.</summary>
  TAtlasExceptionAncestors = class
  public const
    /// <summary>LSP SymbolKind Class.</summary>
    cSymbolClass = 5;
    /// <summary>So lange wartet Atlas auf die Suche nach der Klasse.</summary>
    cSymbolTimeoutMs = 1000;
    /// <summary>So viele Vorfahren fragt Atlas höchstens.</summary>
    cMaxAncestors = 16;
  private
    FClasses: TArray<string>;
    FLists: TArray<TArray<string>>;
  public
    /// <summary>Ist AClass schon gefragt? AList: ihre Vorfahren.</summary>
    function TryGet(const AClass: string; out AList: TArray<string>): Boolean;
    /// <summary>Fragt die Vorfahren von AClass über AQuery (nil: ohne Server) und merkt sie; nächster zuerst.
    /// </summary>
    function Ask(const AClass: string; const AQuery: IAtlasExceptionClassQuery): TArray<string>;
    /// <summary>Vergisst alle Klassen.</summary>
    procedure Clear;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract;

/// <summary>Erster Eintrag, der eine Klasse ist; False ohne.</summary>
function FirstClass(const AItems: TArray<TAtlasHierarchyItem>; out AItem: TAtlasHierarchyItem): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AItems) do
  begin
    if AItems[mIndex].Kind = TAtlasExceptionAncestors.cSymbolClass then
    begin
      AItem := AItems[mIndex];
      Exit(True);
    end;
  end;
  AItem := Default(TAtlasHierarchyItem);
  Result := False;
end;

/// <summary>Deklaration der Klasse AClass im Index; False ohne.</summary>
function FindClass(const AQuery: IAtlasExceptionClassQuery; const AClass: string; out ASymbol: TAtlasSymbol): Boolean;
var
  mSymbols: TArray<TAtlasSymbol>;
  mIndex: Integer;
begin
  mSymbols := AQuery.Symbols(AClass, TAtlasExceptionAncestors.cSymbolTimeoutMs);
  for mIndex := 0 to High(mSymbols) do
  begin
    if (mSymbols[mIndex].Kind = TAtlasExceptionAncestors.cSymbolClass) and
      SameText(mSymbols[mIndex].Name, AClass) then
    begin
      ASymbol := mSymbols[mIndex];
      Exit(True);
    end;
  end;
  ASymbol := Default(TAtlasSymbol);
  Result := False;
end;

/// <summary>Vorfahren von AClass laut Server, nächster zuerst; nil ohne Server oder Klasse.</summary>
function QueryAncestors(const AQuery: IAtlasExceptionClassQuery; const AClass: string): TArray<string>;
var
  mSymbol: TAtlasSymbol;
  mItems: TArray<TAtlasHierarchyItem>;
  mItem: TAtlasHierarchyItem;
begin
  Result := nil;
  if (AQuery = nil) or not FindClass(AQuery, AClass, mSymbol) then
  begin
    Exit;
  end;
  mItems := AQuery.Entries(mSymbol);
  if not FirstClass(mItems, mItem) then
  begin
    Exit;
  end;
  while Length(Result) < TAtlasExceptionAncestors.cMaxAncestors do
  begin
    mItems := AQuery.Supertypes(mItem);
    if not FirstClass(mItems, mItem) then
    begin
      Break;
    end;
    Result := Result + [mItem.Name];
  end;
end;

{ TAtlasExceptionAncestors }

function TAtlasExceptionAncestors.TryGet(const AClass: string; out AList: TArray<string>): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FClasses) do
  begin
    if SameText(FClasses[mIndex], AClass) then
    begin
      AList := Copy(FLists[mIndex]);
      Exit(True);
    end;
  end;
  AList := nil;
  Result := False;
end;

function TAtlasExceptionAncestors.Ask(const AClass: string; const AQuery: IAtlasExceptionClassQuery): TArray<string>;
begin
  Result := QueryAncestors(AQuery, AClass);
  FClasses := FClasses + [AClass];
  SetLength(FLists, Length(FLists) + 1);
  FLists[High(FLists)] := Copy(Result);
end;

procedure TAtlasExceptionAncestors.Clear;
begin
  FClasses := nil;
  FLists := nil;
end;

end.
