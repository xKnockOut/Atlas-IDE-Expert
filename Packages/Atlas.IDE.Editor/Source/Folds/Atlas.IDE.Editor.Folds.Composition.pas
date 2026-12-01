unit Atlas.IDE.Editor.Folds.Composition;

// Setzt das Feature Faltungen zusammen: Die Rechnung (Providers) geht ins Hosting, die Befehle des Hostings gehen
// als TAtlasRegionFoldActions an Menü und Befehle des Moduls (TAtlasEditorFeatureActions.Folds, beim Abbauen
// wieder leer).

interface

uses
  Atlas.IDE.Editor.Folds.Contract;

type
  TAtlasFoldsComposition = record
  public
    /// <summary>Notifier und Zeitgeber für „Regionen beim Öffnen“ anlegen, Befehle setzen.</summary>
    class procedure Install; static;
    class procedure Uninstall; static;
    /// <summary>Befehle des Hostings für Menü und Befehle.</summary>
    class function Actions: TAtlasRegionFoldActions; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Commands.FeatureActions,
  Atlas.IDE.Editor.Folds.Providers.Regions,
  Atlas.IDE.Editor.Folds.Hosting.Regions;

{ TAtlasFoldsComposition }

class procedure TAtlasFoldsComposition.Install;
var
  mFolds: IAtlasRegionFolds;
begin
  mFolds := TAtlasRegionFoldsProvider.Create;
  TAtlasIdeRegionFolds.Install(mFolds);
  TAtlasEditorFeatureActions.Folds := Actions;
end;

class procedure TAtlasFoldsComposition.Uninstall;
begin
  TAtlasEditorFeatureActions.Folds := Default(TAtlasRegionFoldActions);
  TAtlasIdeRegionFolds.Uninstall;
end;

class function TAtlasFoldsComposition.Actions: TAtlasRegionFoldActions;
begin
  Result := Default(TAtlasRegionFoldActions);
  Result.Enabled :=
    function: Boolean
    begin
      Result := TAtlasIdeRegionFolds.Enabled;
    end;
  Result.CollapseAll :=
    procedure
    begin
      TAtlasIdeRegionFolds.CollapseAll;
    end;
  Result.ExpandAll :=
    procedure
    begin
      TAtlasIdeRegionFolds.ExpandAll;
    end;
  Result.ViewActivated :=
    procedure
    begin
      TAtlasIdeRegionFolds.ViewActivated;
    end;
end;

end.
