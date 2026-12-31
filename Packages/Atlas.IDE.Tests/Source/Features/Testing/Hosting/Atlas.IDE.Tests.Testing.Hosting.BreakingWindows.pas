/// <summary>Fenster der Suchen nach dem verursachenden Commit und Block: Ergebnis, Frage nach dem guten Stand und
/// Unterschiede.</summary>
/// <remarks>Setzt IAtlasBreakingWindows mit den Dialogen des Moduls um (#3932, #4003). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.BreakingWindows;

interface

uses
  Atlas.IDE.Tests.Testing.Contract.BreakingSearch;

type
  /// <summary>Zeigt die Fenster der Suchen modal.</summary>
  TAtlasTestsBreakingWindows = class(TInterfacedObject, IAtlasBreakingWindows)
  public
    /// <summary>Ergebnis AInfo zeigen; liefert die Wahl.</summary>
    function Report(const AInfo: TAtlasBreakingInfo): TAtlasBreakingChoice;
    /// <inheritdoc/>
    function AskGoodState(const ATitle, APrompt: string; var ARevision: string): Boolean;
    /// <inheritdoc/>
    procedure ShowDiff(const ATitle: string; const ALines: TArray<string>);
  end;

implementation

uses
  Vcl.Dialogs,
  Atlas.Vcl.Forms.DiffView,
  Atlas.IDE.Tests.Testing.Hosting.BreakingCommitDialog;

{ TAtlasTestsBreakingWindows }

function TAtlasTestsBreakingWindows.Report(const AInfo: TAtlasBreakingInfo): TAtlasBreakingChoice;
begin
  Result := TAtlasTestsBreakingCommitDialog.Execute(AInfo);
end;

function TAtlasTestsBreakingWindows.AskGoodState(const ATitle, APrompt: string; var ARevision: string): Boolean;
begin
  Result := InputQuery(ATitle, APrompt, ARevision);
end;

procedure TAtlasTestsBreakingWindows.ShowDiff(const ATitle: string; const ALines: TArray<string>);
begin
  TAtlasUndoDiffView.Execute(ATitle, ALines);
end;

end.
