unit Atlas.IDE.Base.Shell.Adapters.HelpKeys;

// IAtlasHelpKeys (Atlas.IDE.Base.Foundation.HelpKeys, #3093) über TAtlasIdeHelp: F1 in Fenstern und Optionsseiten
// anderer Features. Die Shell erzeugt die Umsetzung, meldet sie in der Registry an und nimmt sie beim Abbau zurück.
// Liegt in der Shell, weil die Umsetzung das Hosting von ElementHelp braucht.
// Nur im Hauptthread verwenden.

interface

uses
  System.Classes,
  Atlas.IDE.Base.Foundation.HelpKeys;

type
  TAtlasHelpKeys = class(TInterfacedObject, IAtlasHelpKeys)
  public
    procedure AddKey(AOwner: TComponent; const ATopicOf: TAtlasHelpTopicFunc);
    procedure SetWindowTopic(const AWindow: string; const ATopicOf: TAtlasHelpTopicFunc);
  end;

implementation

uses
  Atlas.IDE.Base.ElementHelp.Hosting.Keys;

{ TAtlasHelpKeys }

procedure TAtlasHelpKeys.AddKey(AOwner: TComponent; const ATopicOf: TAtlasHelpTopicFunc);
begin
  TAtlasIdeHelp.AddKey(AOwner, ATopicOf);
end;

procedure TAtlasHelpKeys.SetWindowTopic(const AWindow: string; const ATopicOf: TAtlasHelpTopicFunc);
begin
  TAtlasIdeHelp.SetWindowTopic(AWindow, ATopicOf);
end;

end.
