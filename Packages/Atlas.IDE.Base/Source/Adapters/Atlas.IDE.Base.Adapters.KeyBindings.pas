/// <summary>Tastenbelegung für Features außerhalb der Befehle und Module.</summary>
/// <remarks>
/// IAtlasKeyBindings (Atlas.IDE.Base.Foundation.KeyBindings, #3093): Features außerhalb der Befehle und Module belegen
/// ihre Tasten darüber. Bindung und Konfliktprüfung liegen im Hosting der Befehle; seine Aufrufe reicht die Shell als
/// TAtlasKeyBindingsHooks herein. Sie meldet die Umsetzung in der Registry an und nimmt sie beim Abbau zurück.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Base.Adapters.KeyBindings;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.KeyBindings;

type
  /// <summary>Taste AKey (0 = keine) belegen, bei fremder Belegung nur mit APriority; AWhat für die Meldung.</summary>
  TAtlasKeyRebindProc = reference to procedure(AKey: Word; APriority: Boolean; const AWhat: string);

  /// <summary>Aufrufe einer Taste; alle Felder sind gesetzt.</summary>
  TAtlasKeyBindingParts = record
    Rebind: TAtlasKeyRebindProc;
    /// <summary>Belegte Taste; 0 ohne.</summary>
    Key: TFunc<Word>;
    /// <summary>Taste abmelden; danach wird keines der Felder mehr gerufen.</summary>
    Release: TProc;
  end;

  /// <summary>Neue Taste AName (Anzeige ADisplayName) für AAction, noch ohne Belegung.</summary>
  TAtlasKeyBindingFactory = reference to function(const AName, ADisplayName: string;
    const AAction: TProc): TAtlasKeyBindingParts;
  /// <summary>Wer belegt AShortCut außer Atlas? '' wenn frei.</summary>
  TAtlasForeignKeyOwnerFunc = reference to function(AShortCut: Word): string;
  /// <summary>Darf Atlas AShortCut belegen?</summary>
  TAtlasKeyDecideFunc = reference to function(AShortCut: Word; APriority: Boolean; const AWhat: string): Boolean;

  /// <summary>Liefert die Auskunft „Taste zum Befehl“.</summary>
  TAtlasCommandShortCutsFunc = reference to function: TFunc<string, string>;

  /// <summary>Aufrufe der Tastenbelegung; alle Felder sind gesetzt.</summary>
  TAtlasKeyBindingsHooks = record
    NewBinding: TAtlasKeyBindingFactory;
    Owner: TAtlasForeignKeyOwnerFunc;
    Decide: TAtlasKeyDecideFunc;
    /// <summary>Fremde Vervollständigungen, die Tasten belegen.</summary>
    ForeignCompletions: TFunc<TArray<string>>;
    /// <summary>Taste zu jedem Befehl der Palette; bei jedem Aufruf neu gebaut.</summary>
    CommandShortCuts: TAtlasCommandShortCutsFunc;
  end;

  TAtlasKeyBindings = class(TInterfacedObject, IAtlasKeyBindings)
  private
    FHooks: TAtlasKeyBindingsHooks;
  public
    /// <summary>Tastenbelegung über die Aufrufe AHooks.</summary>
    constructor Create(const AHooks: TAtlasKeyBindingsHooks);
    /// <inheritdoc/>
    function NewBinding(const AName, ADisplayName: string; const AAction: TProc): IAtlasKeyBinding;
    /// <inheritdoc/>
    function Owner(AShortCut: Word): string;
    /// <inheritdoc/>
    function Decide(AShortCut: Word; APriority: Boolean; const AWhat: string): Boolean;
    /// <inheritdoc/>
    function ForeignCompletions: TArray<string>;
    /// <inheritdoc/>
    function CommandShortCuts: TFunc<string, string>;
  end;

implementation

type
  /// <summary>Hält eine Taste; Freigeben meldet sie ab.</summary>
  TKeyBinding = class(TInterfacedObject, IAtlasKeyBinding)
  private
    FParts: TAtlasKeyBindingParts;
  public
    /// <summary>Taste aus den Aufrufen AParts.</summary>
    constructor Create(const AParts: TAtlasKeyBindingParts);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Rebind(AKey: Word; APriority: Boolean; const AWhat: string);
    /// <inheritdoc/>
    function Key: Word;
  end;

{ TKeyBinding }

constructor TKeyBinding.Create(const AParts: TAtlasKeyBindingParts);
begin
  inherited Create;
  FParts := AParts;
end;

destructor TKeyBinding.Destroy;
begin
  if Assigned(FParts.Release) then
  begin
    FParts.Release();
  end;
  inherited Destroy;
end;

procedure TKeyBinding.Rebind(AKey: Word; APriority: Boolean; const AWhat: string);
begin
  FParts.Rebind(AKey, APriority, AWhat);
end;

function TKeyBinding.Key: Word;
begin
  Result := FParts.Key();
end;

{ TAtlasKeyBindings }

constructor TAtlasKeyBindings.Create(const AHooks: TAtlasKeyBindingsHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

function TAtlasKeyBindings.NewBinding(const AName, ADisplayName: string; const AAction: TProc): IAtlasKeyBinding;
begin
  Result := TKeyBinding.Create(FHooks.NewBinding(AName, ADisplayName, AAction));
end;

function TAtlasKeyBindings.Owner(AShortCut: Word): string;
begin
  Result := FHooks.Owner(AShortCut);
end;

function TAtlasKeyBindings.Decide(AShortCut: Word; APriority: Boolean; const AWhat: string): Boolean;
begin
  Result := FHooks.Decide(AShortCut, APriority, AWhat);
end;

function TAtlasKeyBindings.ForeignCompletions: TArray<string>;
begin
  Result := FHooks.ForeignCompletions();
end;

function TAtlasKeyBindings.CommandShortCuts: TFunc<string, string>;
begin
  Result := FHooks.CommandShortCuts();
end;

end.
