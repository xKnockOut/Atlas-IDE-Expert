/// <summary>Marke „Wer gibt das frei?“ (#1877) im Modul Prüfregeln: anlegen, anhalten und einstellen.</summary>
/// <remarks>
/// Hält die laufende Marke (Atlas.IDE.Rules.Ownership.Hosting.Hints) und gibt ihr die Dienste des Servers. Wann sie
/// läuft, entscheidet die Feature-Tabelle von Base; Atlas.IDE.Rules.Shell.Composition meldet das Teil dort
/// an.</remarks>
unit Atlas.IDE.Rules.Shell.OwnershipHints;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Rules.Ownership.Hosting.Hints;

type
  /// <summary>Besitzt die laufende Marke.</summary>
  TAtlasRulesOwnershipHints = class
  private
    FScope: IAtlasModuleScope;
    /// <summary>Laufende Marke; nil vor Start und nach Stop.</summary>
    FHints: TAtlasIdeOwnershipHints;
  public
    /// <summary>Anfragen der Marke an den Server gelten nur, solange AScope angemeldet ist.</summary>
    constructor Create(const AScope: IAtlasModuleScope);
    /// <summary>Hält die Marke an.</summary>
    destructor Destroy; override;
    /// <summary>Legt die Marke an.</summary>
    procedure Start;
    /// <summary>Gibt die Marke frei; ohne laufende Marke passiert nichts.</summary>
    procedure Stop;
    /// <summary>True zwischen Start und Stop.</summary>
    function Started: Boolean;
    /// <summary>editor.ownershipHints, editor.ownershipHints.onlyProblems (#1877) an die laufende Marke.</summary>
    procedure ApplySettings;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Rules.Ownership.Contract,
  Atlas.IDE.Rules.Ownership.Providers.Logic,
  Atlas.IDE.Rules.Shell.ServerServices;

{ TAtlasRulesOwnershipHints }

constructor TAtlasRulesOwnershipHints.Create(const AScope: IAtlasModuleScope);
begin
  inherited Create;
  FScope := AScope;
end;

destructor TAtlasRulesOwnershipHints.Destroy;
begin
  Stop;
  inherited Destroy;
end;

procedure TAtlasRulesOwnershipHints.Start;
begin
  FHints := TAtlasIdeOwnershipHints.Create(TAtlasOwnershipLogic.Create as IAtlasOwnershipLogic,
    TAtlasRulesServerServices.Ownership(FScope));
end;

procedure TAtlasRulesOwnershipHints.Stop;
begin
  FreeAndNil(FHints);
end;

function TAtlasRulesOwnershipHints.Started: Boolean;
begin
  Result := FHints <> nil;
end;

procedure TAtlasRulesOwnershipHints.ApplySettings;
begin
  if FHints <> nil then
  begin
    FHints.ApplySettings;
  end;
end;

end.
