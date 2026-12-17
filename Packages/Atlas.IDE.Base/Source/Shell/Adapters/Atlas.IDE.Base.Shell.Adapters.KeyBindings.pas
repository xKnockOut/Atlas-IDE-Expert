/// <summary>Tastenbelegung für Features außerhalb der Befehle und Module.</summary>
/// <remarks>
/// IAtlasKeyBindings (Atlas.IDE.Base.Foundation.KeyBindings, #3093) über TAtlasIdeKeys und TAtlasIdeKeyBinding:
/// Features außerhalb der Befehle und Module belegen ihre Tasten darüber. Die Shell erzeugt die Umsetzung, meldet
/// sie in der Registry an und nimmt sie beim Abbau zurück. Liegt in der Shell, weil die Umsetzung das Hosting der
/// Befehle (TAtlasIdeKeys) braucht.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Base.Shell.Adapters.KeyBindings;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.KeyBindings;

type
  TAtlasKeyBindings = class(TInterfacedObject, IAtlasKeyBindings)
  public
    /// <inheritdoc/>
    function NewBinding(const AName, ADisplayName: string; const AAction: TProc): IAtlasKeyBinding;
    /// <inheritdoc/>
    function Owner(AShortCut: Word): string;
    /// <inheritdoc/>
    function Decide(AShortCut: Word; APriority: Boolean; const AWhat: string): Boolean;
    /// <inheritdoc/>
    function ForeignCompletions: TArray<string>;
  end;

implementation

uses
  Atlas.IDE.Base.Commands.Hosting.IdeKeys;

type
  /// <summary>Hält eine TAtlasIdeKeyBinding; Freigeben meldet die Taste ab.</summary>
  TKeyBinding = class(TInterfacedObject, IAtlasKeyBinding)
  private
    FBinding: TAtlasIdeKeyBinding;
  public
    constructor Create(const AName, ADisplayName: string; const AAction: TProc);
    destructor Destroy; override;
    procedure Rebind(AKey: Word; APriority: Boolean; const AWhat: string);
    function Key: Word;
  end;

{ TKeyBinding }

constructor TKeyBinding.Create(const AName, ADisplayName: string; const AAction: TProc);
begin
  inherited Create;
  FBinding := TAtlasIdeKeyBinding.CreateWrapped(AName, ADisplayName, AAction);
end;

destructor TKeyBinding.Destroy;
begin
  FBinding.Free;
  inherited Destroy;
end;

procedure TKeyBinding.Rebind(AKey: Word; APriority: Boolean; const AWhat: string);
begin
  FBinding.Rebind(AKey, APriority, AWhat);
end;

function TKeyBinding.Key: Word;
begin
  Result := FBinding.Key;
end;

{ TAtlasKeyBindings }

function TAtlasKeyBindings.NewBinding(const AName, ADisplayName: string; const AAction: TProc): IAtlasKeyBinding;
begin
  Result := TKeyBinding.Create(AName, ADisplayName, AAction);
end;

function TAtlasKeyBindings.Owner(AShortCut: Word): string;
begin
  Result := TAtlasIdeKeys.Owner(AShortCut);
end;

function TAtlasKeyBindings.Decide(AShortCut: Word; APriority: Boolean; const AWhat: string): Boolean;
begin
  Result := TAtlasIdeKeys.Decide(AShortCut, APriority, AWhat);
end;

function TAtlasKeyBindings.ForeignCompletions: TArray<string>;
begin
  Result := TAtlasIdeKeys.ForeignCompletions;
end;

end.
