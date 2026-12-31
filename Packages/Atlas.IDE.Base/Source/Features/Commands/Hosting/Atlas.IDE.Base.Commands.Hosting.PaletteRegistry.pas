/// <summary>Die Befehlspalette der IDE als IAtlasCommandRegistry: Features melden ihre Befehle an, ohne die Palette zu
/// kennen.</summary>
/// <remarks>
/// Die Befehlspalette der IDE (TAtlasIdePalette) als IAtlasCommandRegistry (#520): Features melden ihre Befehle
/// darüber an, ohne die Palette zu kennen. Hält die Palette nicht am Leben; sie gehört der Composition, die auch
/// diesen Adapter erzeugt.</remarks>
unit Atlas.IDE.Base.Commands.Hosting.PaletteRegistry;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Commands.Hosting.Palette,
  Atlas.Plugin.Commands.Contract;

type
  TAtlasPaletteCommandRegistry = class(TInterfacedObject, IAtlasCommandRegistry)
  private
    FPalette: TAtlasIdePalette;
  public
    /// <summary>Adapter auf die Palette APalette, ohne sie am Leben zu halten.</summary>
    constructor Create(APalette: TAtlasIdePalette);
    /// <inheritdoc/>
    procedure RegisterCommand(const AId, ACaption, ADescription: string; const AProc: TProc); overload;
    /// <inheritdoc/>
    procedure RegisterCommand(const AId, ACaption, ADescription: string; const AProc: TProc;
      const AVisible: TFunc<Boolean>); overload;
  end;

implementation

{ TAtlasPaletteCommandRegistry }

constructor TAtlasPaletteCommandRegistry.Create(APalette: TAtlasIdePalette);
begin
  inherited Create;
  FPalette := APalette;
end;

procedure TAtlasPaletteCommandRegistry.RegisterCommand(const AId, ACaption, ADescription: string;
  const AProc: TProc);
begin
  FPalette.RegisterCommand(AId, ACaption, ADescription, AProc);
end;

procedure TAtlasPaletteCommandRegistry.RegisterCommand(const AId, ACaption, ADescription: string;
  const AProc: TProc; const AVisible: TFunc<Boolean>);
begin
  FPalette.RegisterCommand(AId, ACaption, ADescription, AProc, AVisible);
end;

end.
