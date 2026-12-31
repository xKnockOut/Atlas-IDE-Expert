/// <summary>Setzt „Getestet von“ (#1778, #1783, #2627) für die Komposition zusammen: Projektdateien, Testprogramme,
/// Testunits und Optionen wie atlas/affectedTests.</summary>
unit Shell.Composition.CoveredBy;

interface

uses
  Atlas.Common.JsonRpc.Contract,
  Lsp.Adapters.CoveredBy,
  Shell.Composition.AffectedTests;

type
  /// <summary>Erzeugt die Anfragen „Getestet von“.</summary>
  TShellCoveredByRequest = class
  public
    /// <summary>Anfragen atlas/coveredBy, atlas/untestedMethods und atlas/testProfile; der Aufrufer hält sie.</summary>
    class function NewFeature(const AServices: TShellAffectedTestsServices): IJsonRpcFeature; static;
    /// <summary>Projektdateien und Optionen samt Testunits zu AUri.</summary>
    class function ScopeFor(const AServices: TShellAffectedTestsServices; const AUri: string): TLspTestScope; static;
  end;

implementation

uses
  Atlas.Common.Testing.AffectedTests.Types;

{ TShellCoveredByRequest }

class function TShellCoveredByRequest.NewFeature(const AServices: TShellAffectedTestsServices): IJsonRpcFeature;
var
  mShell: TShellAffectedTestsServices;
  mServices: TLspCoveredByServices;
begin
  mShell := AServices;
  mServices := Default(TLspCoveredByServices);
  mServices.Index := AServices.Index;
  mServices.EnsureUnit := AServices.EnsureUnit;
  mServices.Namespaces := AServices.Namespaces;
  mServices.ReadText := AServices.ReadText;
  mServices.AwaitBackground := AServices.AwaitBackground;
  mServices.ScopeFor :=
    function(const AUri: string): TLspTestScope
    begin
      Result := ScopeFor(mShell, AUri);
    end;
  Result := TLspCoveredByProtocol.Create(mServices);
end;

class function TShellCoveredByRequest.ScopeFor(const AServices: TShellAffectedTestsServices;
  const AUri: string): TLspTestScope;
var
  mAffected: TAffectedRequest;
begin
  // Dieselben Projektdateien, Testprogramme und Testunits wie die betroffenen Tests (#1353).
  mAffected := TShellAffectedTestsRequest.RequestFor(AServices, AUri, AServices.Settings.SettingsFor(AUri));
  Result := Default(TLspTestScope);
  Result.Files := mAffected.Files;
  Result.Options := mAffected.Options;
end;

end.
