/// <summary>Setzt das Feature Faltungen zusammen: Rechnung ins Hosting, Befehle an die Shell.</summary>
/// <remarks>
/// Setzt das Feature Faltungen zusammen: Die Rechnung (Providers) geht ins Hosting; die Befehle des Hostings
/// (TAtlasRegionFoldActions) setzt die Shell für Menü und Befehle des Moduls.</remarks>
unit Atlas.IDE.Editor.Folds.Composition;

interface

uses
  Atlas.IDE.Editor.Folds.Contract;

type
  TAtlasFoldsComposition = record
  public
    /// <summary>Notifier und Zeitgeber für „Regionen beim Öffnen“ anlegen.</summary>
    class procedure Install; static;
    /// <summary>Gibt Notifier und Zeitgeber wieder frei.</summary>
    class procedure Uninstall; static;
    /// <summary>Befehle des Hostings für Menü und Befehle.</summary>
    class function Actions: TAtlasRegionFoldActions; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Folds.Providers.Regions,
  Atlas.IDE.Editor.Folds.Hosting.Regions;

{ TAtlasFoldsComposition }

class procedure TAtlasFoldsComposition.Install;
var
  mFolds: IAtlasRegionFolds;
begin
  mFolds := TAtlasRegionFoldsProvider.Create;
  TAtlasIdeRegionFolds.Install(mFolds);
end;

class procedure TAtlasFoldsComposition.Uninstall;
begin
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
