/// <summary>Der mitlaufende Kopf als IAtlasStickyHeader für den CodeInsight-Manager.</summary>
/// <remarks>
/// Der mitlaufende Kopf als IAtlasStickyHeader für den CodeInsight-Manager (#2935): Tooltip und Gehe zu Definition
/// der IDE fragen ihn in der Ansicht, in der Code Insight läuft. Den Kopf reicht die Composition des Features Struktur
/// als TAtlasStickyHeaderSource; Composition.Sources legt den Adapter an und meldet ihn an und ab. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Editor.Adapters.StickyHeader;

interface

uses
  Atlas.IDE.Editor.Structure.Contract,
  Atlas.IDE.Base.Foundation.CodeInsight;

type
  TAtlasStickyHeaderAdapter = class(TInterfacedObject, IAtlasStickyHeader)
  private
    FSource: TAtlasStickyHeaderSource;
  public
    /// <summary>Adapter über die Quelle ASource des mitlaufenden Kopfs.</summary>
    constructor Create(const ASource: TAtlasStickyHeaderSource);
    /// <inheritdoc/>
    function MouseSourceAt(AColumn: Integer; out ALine, AIndex: Integer): TAtlasStickyHit;
    /// <inheritdoc/>
    function TakeCtrlClick(const AFileName: string): Boolean;
  end;

implementation

constructor TAtlasStickyHeaderAdapter.Create(const ASource: TAtlasStickyHeaderSource);
begin
  inherited Create;
  FSource := ASource;
end;

function TAtlasStickyHeaderAdapter.MouseSourceAt(AColumn: Integer; out ALine, AIndex: Integer): TAtlasStickyHit;
begin
  ALine := 0;
  AIndex := -1;
  Result := TAtlasStickyHit.None;
  if not Assigned(FSource.MouseSourceAt) then
  begin
    Exit;
  end;
  case FSource.MouseSourceAt(AColumn, ALine, AIndex) of
    Atlas.IDE.Editor.Structure.Contract.TAtlasStickyHit.Source:
      Result := TAtlasStickyHit.Source;
    Atlas.IDE.Editor.Structure.Contract.TAtlasStickyHit.Covered:
      Result := TAtlasStickyHit.Covered;
  end;
end;

function TAtlasStickyHeaderAdapter.TakeCtrlClick(const AFileName: string): Boolean;
begin
  Result := Assigned(FSource.TakeCtrlClick) and FSource.TakeCtrlClick(AFileName);
end;

end.
