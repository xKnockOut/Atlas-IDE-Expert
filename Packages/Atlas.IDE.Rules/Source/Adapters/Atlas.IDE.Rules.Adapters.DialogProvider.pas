/// <summary>Nennt Base die Dialogklasse mit Regel-Editor.</summary>
/// <remarks>
/// Nennt Base die Dialogklasse mit Regel-Editor (IAtlasSettingsDialogProvider aus
/// Atlas.IDE.Base.Foundation.SettingsSections, #1755). Der Dialog selbst steht in Atlas.IDE.Rules.Shell.SettingsDialog;
/// die Komposition des Moduls reicht seine Klasse herein und meldet den Anbieter an.</remarks>
unit Atlas.IDE.Rules.Adapters.DialogProvider;

interface

uses
  System.Classes,
  Atlas.IDE.Base.Foundation.SettingsSections;

type
  /// <summary>Anbieter der Dialogklasse für Base (IAtlasSettingsDialogProvider).</summary>
  TAtlasRulesDialogProvider = class(TInterfacedObject, IAtlasSettingsDialogProvider)
  private
    FDialogClass: TComponentClass;
  public
    /// <summary>ADialogClass: Dialog der Einstellungsdateien mit Regel-Editor.</summary>
    constructor Create(ADialogClass: TComponentClass);
    /// <inheritdoc/>
    function DialogClass: TComponentClass;
  end;

implementation

{ TAtlasRulesDialogProvider }

constructor TAtlasRulesDialogProvider.Create(ADialogClass: TComponentClass);
begin
  inherited Create;
  FDialogClass := ADialogClass;
end;

function TAtlasRulesDialogProvider.DialogClass: TComponentClass;
begin
  Result := FDialogClass;
end;

end.
