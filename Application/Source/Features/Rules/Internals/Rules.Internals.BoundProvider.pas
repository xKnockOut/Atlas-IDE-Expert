/// <summary>Grundlage der Anbieter, die mit gebundenen Regeln, Projekten und Symbolen prüfen.</summary>
/// <remarks>
/// Vorfahr der Anbieter Rules.Providers.TextChecks und Rules.Providers.BulkFix: Der Host gibt Regeln, Projekt und
/// Symbole beim Anlegen mit.
/// </remarks>
unit Rules.Internals.BoundProvider;

interface

uses
  System.SysUtils,
  Atlas.Common.Pascal.Contract,
  Rules.Contract,
  Atlas.Common.Checks.Contract;

type
  /// <summary>Grundlage der Anbieter, die mit Regeln, Projekt und Symbolen prüfen, die der Host beim Anlegen
  /// bindet (IRuleTextChecks, IRuleBulkFix).</summary>
  TBoundRuleProvider = class(TInterfacedObject)
  protected
    FRules: TArray<IRule>;
    FProject: TCheckProjectFunc;
    FSource: TPascalSourceFunc;
  public
    /// <summary>ARules: die geprüften Regeln; AProject nil = ohne Index, ASource nil = Vordefinitionen (Win32).
    /// </summary>
    constructor Create(const ARules: TArray<IRule>; const AProject: TCheckProjectFunc;
      const ASource: TPascalSourceFunc);
  end;

implementation

{ TBoundRuleProvider }

constructor TBoundRuleProvider.Create(const ARules: TArray<IRule>; const AProject: TCheckProjectFunc;
  const ASource: TPascalSourceFunc);
begin
  inherited Create;
  FRules := ARules;
  FProject := AProject;
  FSource := ASource;
end;

end.
