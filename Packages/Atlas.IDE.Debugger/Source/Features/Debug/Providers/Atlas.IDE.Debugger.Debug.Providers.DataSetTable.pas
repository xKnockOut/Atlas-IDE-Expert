/// <summary>Logik der Datenmenge als Tabelle für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik der Datenmenge als Tabelle für das Hosting (#3093): füllt TAtlasDebugDataSetTableLogic mit
/// TAtlasDataSetTable und TAtlasDataSetReader (Root) und legt sie in TAtlasDebugDataSetTableSlot ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.DataSetTable;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.DataSetTable;

/// <summary>Logik der Datenmenge als Tabelle aus Root.</summary>
function DataSetTableLogic: TAtlasDebugDataSetTableLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseDataSetTableLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseDataSetTableLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.Visualizers,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.IDE.Debugger.Debug.Internals.DataSetTable;

/// <summary>Untersuchen, Weg wählen und Seiten lesen.</summary>
procedure FillRead(var ALogic: TAtlasDebugDataSetTableLogic);
begin
  ALogic.Probe :=
    function(const AExpression: string; const AContext: TAtlasVisualizerContext): TAtlasDataSetInfo
    begin
      Result := TAtlasDataSetTable.Probe(AExpression, AContext);
    end;
  ALogic.WayFor :=
    function(const AInfo: TAtlasDataSetInfo; AMove: TAtlasDataSetMoveCursor; AConsented: Boolean): TAtlasDataSetWay
    begin
      Result := TAtlasDataSetTable.WayFor(AInfo, AMove, AConsented);
    end;
  ALogic.MoveCursorOf :=
    function(const AName: string): TAtlasDataSetMoveCursor
    begin
      Result := TAtlasDataSetTable.MoveCursorOf(AName);
    end;
  ALogic.NewReader :=
    function(const AExpression: string; const AInfo: TAtlasDataSetInfo; AWay: TAtlasDataSetWay; AFirst: Int64;
      ACount: Integer): IAtlasDataSetReader
    begin
      Result := TAtlasDataSetReader.Create(AExpression, AInfo, AWay, AFirst, ACount);
    end;
end;

/// <summary>Springen, Ändern und Kopieren.</summary>
procedure FillChange(var ALogic: TAtlasDebugDataSetTableLogic);
begin
  ALogic.MoveTo :=
    function(const AExpression: string; const AInfo: TAtlasDataSetInfo; ARecNo: Int64;
      const AContext: TAtlasVisualizerContext; out AMessage: string): Boolean
    begin
      Result := TAtlasDataSetTable.MoveTo(AExpression, AInfo, ARecNo, AContext, AMessage);
    end;
  ALogic.EditCell :=
    function(const AExpression: string; const AInfo: TAtlasDataSetInfo; const ACell: TAtlasDataSetCell;
      const AContext: TAtlasVisualizerContext; const AModify: TAtlasDataSetModify; out AMessage: string): Boolean
    begin
      Result := TAtlasDataSetTable.EditCell(AExpression, AInfo, ACell, AContext, AModify, AMessage);
    end;
  ALogic.ToCsv :=
    function(const ANames: TArray<string>; const ARows: TArray<TAtlasDataSetRow>): string
    begin
      Result := TAtlasDataSetTable.ToCsv(ANames, ARows);
    end;
  ALogic.ToJson :=
    function(const ANames: TArray<string>; const ARows: TArray<TAtlasDataSetRow>): string
    begin
      Result := TAtlasDataSetTable.ToJson(ANames, ARows);
    end;
end;

function DataSetTableLogic: TAtlasDebugDataSetTableLogic;
begin
  Result := Default(TAtlasDebugDataSetTableLogic);
  FillRead(Result);
  FillChange(Result);
end;

procedure UseDataSetTableLogic;
begin
  TAtlasDebugDataSetTableSlot.Use(DataSetTableLogic);
end;

procedure ReleaseDataSetTableLogic;
begin
  TAtlasDebugDataSetTableSlot.Release;
end;

end.
