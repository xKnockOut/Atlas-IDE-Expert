/// <summary>Anpassbare Leisten des Fensters „Atlas-Selbsttest“: welche Teile es gibt und in welchen Gruppen sie
/// stehen.</summary>
/// <remarks>
/// Anpassbare Leisten des Fensters „Atlas-Selbsttest“ (#3638): Welche Teile der Benutzer ein- und ausblendet, regelt
/// TAtlasBarCustomizer (Menü der Leisten und des Baums, gespeichert je Fenster). Hier steht, welche Teile es gibt und
/// in welchen Gruppen sie stehen: die Befehlsknöpfe, die Filter (Satz, nur fehlgeschlagene, Suche), Status- und
/// Tastenzeile.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.BarSetup;

interface

uses
  Vcl.Controls,
  Vcl.ComCtrls,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Bar,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Bottom,
  Atlas.Vcl.Controls.BarCustomizer;

type
  TAtlasSelfTestBarSetup = class
  public
    /// <summary>Legt den Customizer für AFrame an, meldet die Teile aus AParts und ABottom an, hängt sein Menü an
    /// die Statuszeile und an ATree und lädt den gespeicherten Zustand.</summary>
    class function Apply(AFrame: TWinControl; const AParts: TAtlasSelfTestBarParts; ABottom: TAtlasSelfTestBottom;
      ATree: TTreeView): TAtlasBarCustomizer; static;
  end;

implementation

uses
  Vcl.StdCtrls,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Texts;

const
  cBarsId = 'atlas.selftest';

{ TAtlasSelfTestBarSetup }

class function TAtlasSelfTestBarSetup.Apply(AFrame: TWinControl; const AParts: TAtlasSelfTestBarParts;
  ABottom: TAtlasSelfTestBottom; ATree: TTreeView): TAtlasBarCustomizer;
var
  mOnlyFailed: TCheckBox;
  mSearch: TEdit;
begin
  mOnlyFailed := AParts.OnlyFailed;
  mSearch := AParts.Search;
  Result := TAtlasBarCustomizer.Create(AFrame, cBarsId);
  Result.AddControl('runAll', AParts.RunAll);
  Result.AddControl('runFailed', AParts.RunFailed);
  Result.AddControl('runSelected', AParts.RunSelected);
  Result.AddControl('saveReport', AParts.SaveReport);
  Result.EndGroup;
  Result.Add('set', TAtlasSelfTestHostingTexts.Text(TAtlasSelfTestHostingTextId.SetField), [AParts.SetBox]);
  Result.AddControl('onlyFailed', AParts.OnlyFailed);
  // Ein ausgeblendeter Filter filtert nicht mehr.
  Result.SetOnHide('onlyFailed',
    procedure
    begin
      mOnlyFailed.Checked := False;
    end);
  Result.Add('search', TAtlasBarCustomizer.Text(TAtlasBarTextId.SearchField), [AParts.SearchBar]);
  Result.SetOnHide('search',
    procedure
    begin
      mSearch.Text := '';
    end);
  Result.EndGroup;
  Result.Add('status', TAtlasBarCustomizer.Text(TAtlasBarTextId.StatusLine), [ABottom.StatusBar]);
  Result.Add('keys', TAtlasBarCustomizer.Text(TAtlasBarTextId.KeyLine), [ABottom.Keys]);
  Result.AddBars(AParts.Flows);
  Result.AttachMenu(ABottom.Status);
  ATree.PopupMenu := Result.BarMenu;
  Result.Load;
end;

end.
