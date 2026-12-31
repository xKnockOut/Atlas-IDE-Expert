/// <summary>Marke „Wer gibt das frei?“ (#1877) im Modul Prüfregeln: anlegen, anhalten und einstellen.</summary>
/// <remarks>
/// Hält die laufende Marke (Atlas.IDE.Rules.Ownership.Hosting.Hints) und gibt ihr die Dienste des Servers. Wann sie
/// läuft, entscheidet die Feature-Tabelle von Base; Atlas.IDE.Rules.Shell.Composition meldet das Teil dort
/// an.</remarks>
unit Atlas.IDE.Rules.Shell.OwnershipHints;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasRulesOwnershipHints = class
  public
    /// <summary>Legt die Marke an; ihre Anfragen an den Server gelten nur, solange AScope angemeldet ist.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Gibt die Marke frei; ohne laufende Marke passiert nichts.</summary>
    class procedure Stop; static;
    /// <summary>True zwischen Start und Stop.</summary>
    class function Started: Boolean; static;
    /// <summary>editor.ownershipHints, editor.ownershipHints.onlyProblems (#1877) an die laufende Marke.</summary>
    class procedure ApplySettings; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Rules.Ownership.Contract,
  Atlas.IDE.Rules.Ownership.Providers.Logic,
  Atlas.IDE.Rules.Ownership.Hosting.Hints,
  Atlas.IDE.Rules.Shell.ServerServices;

var
  GHints: TAtlasIdeOwnershipHints;

{ TAtlasRulesOwnershipHints }

class procedure TAtlasRulesOwnershipHints.Start(const AScope: IAtlasModuleScope);
begin
  GHints := TAtlasIdeOwnershipHints.Create(TAtlasOwnershipLogic.Create as IAtlasOwnershipLogic,
    TAtlasRulesServerServices.Ownership(AScope));
end;

class procedure TAtlasRulesOwnershipHints.Stop;
begin
  FreeAndNil(GHints);
end;

class function TAtlasRulesOwnershipHints.Started: Boolean;
begin
  Result := GHints <> nil;
end;

class procedure TAtlasRulesOwnershipHints.ApplySettings;
begin
  if GHints <> nil then
  begin
    GHints.ApplySettings;
  end;
end;

end.
