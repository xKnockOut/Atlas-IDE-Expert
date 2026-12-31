/// <summary>Logik der Datenmenge als Tabelle für das Hosting, umgesetzt mit den Internals des Features
/// (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.DataSetTable;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.DataSetTable,
  Atlas.IDE.Debugger.Debug.Contract.Visualizers;

type
  /// <summary>Setzt IAtlasDebugDataSetTableLogic um.</summary>
  TAtlasDebugDataSetTableLogic = class(TInterfacedObject, IAtlasDebugDataSetTableLogic)
  public
    /// <inheritdoc/>
    function Probe(const AExpression: string; const AContext: TAtlasVisualizerContext): TAtlasDataSetInfo;
    /// <inheritdoc/>
    function WayFor(const AInfo: TAtlasDataSetInfo; AMove: TAtlasDataSetMoveCursor;
      AConsented: Boolean): TAtlasDataSetWay;
    /// <inheritdoc/>
    function MoveTo(const AExpression: string; const AInfo: TAtlasDataSetInfo; ARecNo: Int64;
      const AContext: TAtlasVisualizerContext; out AMessage: string): Boolean;
    /// <inheritdoc/>
    function EditCell(const AExpression: string; const AInfo: TAtlasDataSetInfo; const ACell: TAtlasDataSetCell;
      const AContext: TAtlasVisualizerContext; const AModify: TAtlasDataSetModify; out AMessage: string): Boolean;
    /// <inheritdoc/>
    function ToCsv(const ANames: TArray<string>; const ARows: TArray<TAtlasDataSetRow>): string;
    /// <inheritdoc/>
    function ToJson(const ANames: TArray<string>; const ARows: TArray<TAtlasDataSetRow>): string;
    /// <inheritdoc/>
    function MoveCursorOf(const AName: string): TAtlasDataSetMoveCursor;
    /// <inheritdoc/>
    function NewReader(const AExpression: string; const AInfo: TAtlasDataSetInfo; AWay: TAtlasDataSetWay;
      AFirst: Int64; ACount: Integer): IAtlasDataSetReader;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.DataSetTable;

{ TAtlasDebugDataSetTableLogic }

function TAtlasDebugDataSetTableLogic.Probe(const AExpression: string;
  const AContext: TAtlasVisualizerContext): TAtlasDataSetInfo;
begin
  Result := TAtlasDataSetTable.Probe(AExpression, AContext);
end;

function TAtlasDebugDataSetTableLogic.WayFor(const AInfo: TAtlasDataSetInfo; AMove: TAtlasDataSetMoveCursor;
  AConsented: Boolean): TAtlasDataSetWay;
begin
  Result := TAtlasDataSetTable.WayFor(AInfo, AMove, AConsented);
end;

function TAtlasDebugDataSetTableLogic.MoveTo(const AExpression: string; const AInfo: TAtlasDataSetInfo; ARecNo: Int64;
  const AContext: TAtlasVisualizerContext; out AMessage: string): Boolean;
begin
  Result := TAtlasDataSetTable.MoveTo(AExpression, AInfo, ARecNo, AContext, AMessage);
end;

function TAtlasDebugDataSetTableLogic.EditCell(const AExpression: string; const AInfo: TAtlasDataSetInfo;
  const ACell: TAtlasDataSetCell; const AContext: TAtlasVisualizerContext; const AModify: TAtlasDataSetModify;
  out AMessage: string): Boolean;
begin
  Result := TAtlasDataSetTable.EditCell(AExpression, AInfo, ACell, AContext, AModify, AMessage);
end;

function TAtlasDebugDataSetTableLogic.ToCsv(const ANames: TArray<string>;
  const ARows: TArray<TAtlasDataSetRow>): string;
begin
  Result := TAtlasDataSetTable.ToCsv(ANames, ARows);
end;

function TAtlasDebugDataSetTableLogic.ToJson(const ANames: TArray<string>;
  const ARows: TArray<TAtlasDataSetRow>): string;
begin
  Result := TAtlasDataSetTable.ToJson(ANames, ARows);
end;

function TAtlasDebugDataSetTableLogic.MoveCursorOf(const AName: string): TAtlasDataSetMoveCursor;
begin
  Result := TAtlasDataSetTable.MoveCursorOf(AName);
end;

function TAtlasDebugDataSetTableLogic.NewReader(const AExpression: string; const AInfo: TAtlasDataSetInfo;
  AWay: TAtlasDataSetWay; AFirst: Int64; ACount: Integer): IAtlasDataSetReader;
begin
  Result := TAtlasDataSetReader.Create(AExpression, AInfo, AWay, AFirst, ACount);
end;

end.
