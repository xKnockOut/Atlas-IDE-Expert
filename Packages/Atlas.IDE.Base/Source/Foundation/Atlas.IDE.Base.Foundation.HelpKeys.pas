/// <summary>Vertrag zwischen den Features von Base: F1 zu Atlas-Elementen an einen Frame oder ein Dockfenster
/// hängen.</summary>
/// <remarks>
/// Vertrag zwischen den Features von Base (#3093): F1 zu Atlas-Elementen (#1886) an einen Frame oder ein Dockfenster
/// hängen, ohne das Feature ElementHelp von Base (Atlas.IDE.Base.ElementHelp.Hosting.Keys) einzubinden. Die Hilfe
/// selbst zeigt der Anbieter von IAtlasHelpProvider (Atlas.IDE.Base.Foundation.Help, Modul Hilfe).
/// Base stellt IAtlasHelpKeys ab der Unit-Initialisierung in der Registry bereit; die Shell holt es und reicht es den
/// Features.
/// Nur Interfaces und Typen, kein Code. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Base.Foundation.HelpKeys;

interface

uses
  System.Classes,
  Atlas.IDE.Base.Foundation.Help;

type
  /// <summary>Kennung des Elements unter dem Fokus; False ohne.</summary>
  TAtlasHelpTopicFunc = reference to function(out ATopic: TAtlasHelpTopic): Boolean;

  /// <summary>Stellt Base bereit: F1 in Atlas-Fenstern und Optionsseiten.</summary>
  IAtlasHelpKeys = interface
    ['{77D15BDD-B624-4F11-8727-D4068CEF0E47}']
    /// <summary>F1 in AOwner (Frame eines Atlas-Fensters, Optionsseite): Hilfe zu ATopicOf. Die Aktion gehört
    /// AOwner und geht mit ihm.</summary>
    procedure AddKey(AOwner: TComponent; const ATopicOf: TAtlasHelpTopicFunc);
    /// <summary>Genauere Kennung für F1 im Dockfenster AWindow; ohne bzw. bei False gilt das Fenster.</summary>
    procedure SetWindowTopic(const AWindow: string; const ATopicOf: TAtlasHelpTopicFunc);
  end;

implementation

end.
