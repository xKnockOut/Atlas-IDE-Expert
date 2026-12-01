unit Atlas.IDE.Help.Adapters.Module;

// Modulklasse der Hilfe (#1886): erfüllt IAtlasModule und die Beiträge, die die Composition
// (Atlas.IDE.Help.Shell.Composition) über den Scope des Moduls bereitstellt:
// - IAtlasHelpProvider (Atlas.IDE.Base.Foundation.Help): Base fragt ihn bei F1 in Atlas-Fenstern und auf der
//   Optionsseite (TAtlasIdeHelp).
// - IAtlasKeySource: F1 im Editor mit Rückfall. Steht die Einfügemarke auf einem Atlas-Befund, öffnet F1 dessen
//   Regelseite; sonst geht die Taste an die Hilfe der IDE.
// Ziele, Seiten und die Regel an der Einfügemarke reicht die Shell (Atlas.IDE.Help.Shell.Composition) als
// Methodenreferenzen im Konstruktor; die Modulklasse kennt keine Unit des Features.

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Help;

type
  /// <summary>Hilfe zu einem Element: Seite vorhanden bzw. Seite geöffnet.</summary>
  TAtlasHelpTopicFunc = TFunc<TAtlasHelpTopic, Boolean>;

  TAtlasHelpModule = class(TInterfacedObject, IAtlasModule, IAtlasHelpProvider, IAtlasKeySource)
  public const
    cModuleId = 'atlas.help';
    cSwitch = 'help';
    cFindingKeyId = 'Atlas.HelpFinding';
  private
    FActive: Boolean;
    FHasHelp: TAtlasHelpTopicFunc;
    FShowHelp: TAtlasHelpTopicFunc;
    FFindingHelp: TFunc<Boolean>;
    FKeyCaption: string;
  public
    /// <summary>AHasHelp/AShowHelp: Seite zu einem Element; AFindingHelp: F1 am Befund (False = Taste an die IDE);
    /// AKeyCaption: Name der Taste in der Tastenübersicht.</summary>
    constructor Create(const AHasHelp, AShowHelp: TAtlasHelpTopicFunc; const AFindingHelp: TFunc<Boolean>;
      const AKeyCaption: string);
    function Info: TAtlasModuleInfo;
    procedure Start;
    procedure Stop;
    function IsActive: Boolean;
    function HasHelp(const ATopic: TAtlasHelpTopic): Boolean;
    function ShowHelp(const ATopic: TAtlasHelpTopic): Boolean;
    function Keys: TArray<TAtlasModuleKey>;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Menus,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Core.ModuleHost;

{ TAtlasHelpModule }

constructor TAtlasHelpModule.Create(const AHasHelp, AShowHelp: TAtlasHelpTopicFunc;
  const AFindingHelp: TFunc<Boolean>; const AKeyCaption: string);
begin
  inherited Create;
  FHasHelp := AHasHelp;
  FShowHelp := AShowHelp;
  FFindingHelp := AFindingHelp;
  FKeyCaption := AKeyCaption;
end;

function TAtlasHelpModule.Info: TAtlasModuleInfo;
begin
  // Nur Verweise auf die Doku, kein Editoreingriff: auch im abgesicherten Start.
  Result := TAtlasModuleHost.Info(cModuleId, 'Help', TAtlasVersion.cVersion, HInstance,
    TAtlasSafeLevel.Safe, cSwitch);
end;

procedure TAtlasHelpModule.Start;
begin
  FActive := True;
end;

procedure TAtlasHelpModule.Stop;
begin
  FActive := False;
end;

function TAtlasHelpModule.IsActive: Boolean;
begin
  Result := FActive;
end;

function TAtlasHelpModule.HasHelp(const ATopic: TAtlasHelpTopic): Boolean;
begin
  Result := FActive and FHasHelp(ATopic);
end;

function TAtlasHelpModule.ShowHelp(const ATopic: TAtlasHelpTopic): Boolean;
begin
  Result := FActive and FShowHelp(ATopic);
end;

function TAtlasHelpModule.Keys: TArray<TAtlasModuleKey>;
var
  mKey: TAtlasModuleKey;
begin
  mKey := Default(TAtlasModuleKey);
  mKey.Id := cFindingKeyId;
  mKey.Caption := FKeyCaption;
  mKey.Key := ShortCut(VK_F1, []);
  // Vorrang vor der Hilfe der IDE, aber nur auf einem Befund: ohne Befund geht F1 weiter (Attempt = False).
  mKey.Priority := TAtlasKeyPriority.Take;
  mKey.Attempt := FFindingHelp;
  Result := [mKey];
end;

end.
