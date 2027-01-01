/// <summary>Setzt das Feature Faltungen zusammen: Rechnung ins Hosting, Befehle an die Shell.</summary>
/// <remarks>
/// Setzt das Feature Faltungen zusammen: Die Rechnung (Providers) geht ins Hosting; die Befehle des Hostings
/// (TAtlasRegionFoldActions, TAtlasBlockFoldActions) setzt die Shell für Menü und Befehle des Moduls.</remarks>
unit Atlas.IDE.Editor.Folds.Composition;

interface

uses
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Editor.Folds.Contract,
  Atlas.IDE.Editor.Folds.Hosting.Blocks,
  Atlas.IDE.Editor.Folds.Hosting.Regions;

type
  /// <summary>Zusammensetzung des Features.</summary>
  TAtlasFoldsComposition = record
  private class var
    FRegions: TAtlasIdeRegionFolds;
    FBlocks: TAtlasIdeBlockFolds;
  public
    /// <summary>Notifier und Zeitgeber für „Regionen beim Öffnen“ und die Befehle für große Blöcke anlegen; AView
    /// gibt ihnen Sitzung, Meldungszeile und obere Ansicht.</summary>
    class procedure Install(const AView: TAtlasEditorCommandView); static;
    /// <summary>Gibt Notifier und Zeitgeber wieder frei.</summary>
    class procedure Uninstall; static;
    /// <summary>Befehle des Hostings für Menü und Befehle; ohne Install aus und ohne Wirkung.</summary>
    class function Actions: TAtlasRegionFoldActions; static;
    /// <summary>Befehle für große Blöcke; ohne Install tun sie nichts.</summary>
    class function BlockActions: TAtlasBlockFoldActions; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Editor.Folds.Contract.Blocks,
  Atlas.IDE.Editor.Folds.Providers.Blocks,
  Atlas.IDE.Editor.Folds.Providers.Regions;

{ TAtlasFoldsComposition }

class procedure TAtlasFoldsComposition.Install(const AView: TAtlasEditorCommandView);
var
  mFolds: IAtlasRegionFolds;
  mBlocks: IAtlasBlockFolds;
begin
  if FRegions = nil then
  begin
    mFolds := TAtlasRegionFoldsProvider.Create;
    FRegions := TAtlasIdeRegionFolds.Create(mFolds);
  end;
  // Große Blöcke einklappen (#2795).
  if FBlocks = nil then
  begin
    mBlocks := TAtlasBlockFoldsProvider.Create;
    FBlocks := TAtlasIdeBlockFolds.Create(mBlocks, AView);
  end;
end;

class procedure TAtlasFoldsComposition.Uninstall;
begin
  FreeAndNil(FBlocks);
  FreeAndNil(FRegions);
end;

class function TAtlasFoldsComposition.Actions: TAtlasRegionFoldActions;
begin
  Result := Default(TAtlasRegionFoldActions);
  Result.Enabled :=
    function: Boolean
    begin
      Result := (FRegions <> nil) and FRegions.Enabled;
    end;
  Result.CollapseAll :=
    procedure
    begin
      if FRegions <> nil then
      begin
        FRegions.CollapseAll;
      end;
    end;
  Result.ExpandAll :=
    procedure
    begin
      if FRegions <> nil then
      begin
        FRegions.ExpandAll;
      end;
    end;
  Result.ViewActivated :=
    procedure
    begin
      if FRegions <> nil then
      begin
        FRegions.ViewActivated;
      end;
    end;
end;

class function TAtlasFoldsComposition.BlockActions: TAtlasBlockFoldActions;
begin
  Result := Default(TAtlasBlockFoldActions);
  Result.Enabled :=
    function: Boolean
    begin
      Result := TAtlasIdeBlockFolds.Enabled;
    end;
  Result.FoldAtCursor :=
    procedure
    begin
      if FBlocks <> nil then
      begin
        FBlocks.FoldAtCursor;
      end;
    end;
  Result.FoldLarge :=
    procedure
    begin
      if FBlocks <> nil then
      begin
        FBlocks.FoldLarge;
      end;
    end;
  Result.UnfoldAll :=
    procedure
    begin
      if FBlocks <> nil then
      begin
        FBlocks.UnfoldAll;
      end;
    end;
end;

end.
