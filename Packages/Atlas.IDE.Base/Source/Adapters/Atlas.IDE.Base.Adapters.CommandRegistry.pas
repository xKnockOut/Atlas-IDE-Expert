/// <summary>Die Befehlspalette der IDE als IAtlasCommandRegistry: Features melden ihre Befehle an, ohne die Palette zu
/// kennen.</summary>
/// <remarks>
/// IAtlasCommandRegistry (#520) für die Befehlspalette: Features melden ihre Befehle darüber an, ohne die Palette zu
/// kennen. Die Palette gehört der Composition; sie reicht deren Anmeldung herein und hält sie länger am Leben als
/// diesen Adapter.</remarks>
unit Atlas.IDE.Base.Adapters.CommandRegistry;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Contract;

type
  /// <summary>Befehl AId anmelden; er erscheint nur, solange AVisible True liefert (nil = immer).</summary>
  TAtlasCommandRegisterProc = reference to procedure(const AId, ACaption, ADescription: string; const AProc: TProc;
    const AVisible: TFunc<Boolean>);

  TAtlasPaletteCommandRegistry = class(TInterfacedObject, IAtlasCommandRegistry)
  private
    FRegister: TAtlasCommandRegisterProc;
  public
    /// <summary>Anmeldung über ARegister.</summary>
    constructor Create(const ARegister: TAtlasCommandRegisterProc);
    /// <inheritdoc/>
    procedure RegisterCommand(const AId, ACaption, ADescription: string; const AProc: TProc); overload;
    /// <inheritdoc/>
    procedure RegisterCommand(const AId, ACaption, ADescription: string; const AProc: TProc;
      const AVisible: TFunc<Boolean>); overload;
  end;

implementation

{ TAtlasPaletteCommandRegistry }

constructor TAtlasPaletteCommandRegistry.Create(const ARegister: TAtlasCommandRegisterProc);
begin
  inherited Create;
  FRegister := ARegister;
end;

procedure TAtlasPaletteCommandRegistry.RegisterCommand(const AId, ACaption, ADescription: string;
  const AProc: TProc);
begin
  FRegister(AId, ACaption, ADescription, AProc, nil);
end;

procedure TAtlasPaletteCommandRegistry.RegisterCommand(const AId, ACaption, ADescription: string;
  const AProc: TProc; const AVisible: TFunc<Boolean>);
begin
  FRegister(AId, ACaption, ADescription, AProc, AVisible);
end;

end.
