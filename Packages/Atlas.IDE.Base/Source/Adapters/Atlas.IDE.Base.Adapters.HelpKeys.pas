/// <summary>F1 in Fenstern und Optionsseiten anderer Features.</summary>
/// <remarks>
/// IAtlasHelpKeys (Atlas.IDE.Base.Foundation.HelpKeys, #3093) für Fenster und Optionsseiten anderer Features. Die
/// Tasten legt das Hosting von ElementHelp an; seine Aufrufe reicht die Shell als TAtlasHelpKeysHooks herein. Sie
/// meldet die Umsetzung in der Registry an und nimmt sie beim Abbau zurück.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Base.Adapters.HelpKeys;

interface

uses
  System.Classes,
  Atlas.IDE.Base.Foundation.HelpKeys;

type
  /// <summary>F1 in AOwner: Hilfe zu ATopicOf.</summary>
  TAtlasHelpAddKeyProc = reference to procedure(AOwner: TComponent; const ATopicOf: TAtlasHelpTopicFunc);
  /// <summary>Genauere Kennung für F1 im Dockfenster AWindow.</summary>
  TAtlasHelpWindowTopicProc = reference to procedure(const AWindow: string; const ATopicOf: TAtlasHelpTopicFunc);

  /// <summary>Aufrufe der Hilfetasten; alle Felder sind gesetzt.</summary>
  TAtlasHelpKeysHooks = record
    AddKey: TAtlasHelpAddKeyProc;
    SetWindowTopic: TAtlasHelpWindowTopicProc;
  end;

  TAtlasHelpKeys = class(TInterfacedObject, IAtlasHelpKeys)
  private
    FHooks: TAtlasHelpKeysHooks;
  public
    /// <summary>Hilfetasten über die Aufrufe AHooks.</summary>
    constructor Create(const AHooks: TAtlasHelpKeysHooks);
    /// <inheritdoc/>
    procedure AddKey(AOwner: TComponent; const ATopicOf: TAtlasHelpTopicFunc);
    /// <inheritdoc/>
    procedure SetWindowTopic(const AWindow: string; const ATopicOf: TAtlasHelpTopicFunc);
  end;

implementation

{ TAtlasHelpKeys }

constructor TAtlasHelpKeys.Create(const AHooks: TAtlasHelpKeysHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

procedure TAtlasHelpKeys.AddKey(AOwner: TComponent; const ATopicOf: TAtlasHelpTopicFunc);
begin
  FHooks.AddKey(AOwner, ATopicOf);
end;

procedure TAtlasHelpKeys.SetWindowTopic(const AWindow: string; const ATopicOf: TAtlasHelpTopicFunc);
begin
  FHooks.SetWindowTopic(AWindow, ATopicOf);
end;

end.
