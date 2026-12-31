/// <summary>Umsetzung des Vertrags für benannte Layouts.</summary>
/// <remarks>
/// Reicht die Aufrufe der Shell (Atlas.IDE.Welcome.Page.Contract.Layouts) an die Logik des Features weiter.</remarks>
unit Atlas.IDE.Welcome.Page.Providers.LayoutRules;

interface

uses
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Layouts;

type
  /// <summary>Umsetzung von IAtlasWelcomeLayoutRules.</summary>
  TAtlasWelcomeLayoutRules = class(TInterfacedObject, IAtlasWelcomeLayoutRules)
  public
    /// <inheritdoc/>
    function FromJson(const AText, AActive: string): TAtlasWelcomeLayouts;
    /// <inheritdoc/>
    function ToJson(const ALayouts: TAtlasWelcomeLayouts): string;
    /// <inheritdoc/>
    function MovedToTop(const ALayout: TAtlasWelcomeLayout; const AId: string): TAtlasWelcomeLayout;
    /// <inheritdoc/>
    function WithVisible(const ALayout: TAtlasWelcomeLayout; const AId: string; AVisible: Boolean): TAtlasWelcomeLayout;
    /// <inheritdoc/>
    function Adopted(const ALayout: TAtlasWelcomeLayout; const AIds: TArray<string>;
      const AWeight: TAtlasWelcomeWeight; out AAdded: TArray<string>): TAtlasWelcomeLayout;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Internals.Layout,
  Atlas.IDE.Welcome.Page.Internals.Layouts;

{ TAtlasWelcomeLayoutRules }

function TAtlasWelcomeLayoutRules.FromJson(const AText, AActive: string): TAtlasWelcomeLayouts;
begin
  Result := TAtlasWelcomeLayouts.FromJson(AText, AActive);
end;

function TAtlasWelcomeLayoutRules.ToJson(const ALayouts: TAtlasWelcomeLayouts): string;
begin
  Result := ALayouts.ToJson;
end;

function TAtlasWelcomeLayoutRules.MovedToTop(const ALayout: TAtlasWelcomeLayout;
  const AId: string): TAtlasWelcomeLayout;
begin
  Result := ALayout.MovedToTop(AId);
end;

function TAtlasWelcomeLayoutRules.WithVisible(const ALayout: TAtlasWelcomeLayout; const AId: string;
  AVisible: Boolean): TAtlasWelcomeLayout;
begin
  Result := ALayout.WithVisible(AId, AVisible);
end;

function TAtlasWelcomeLayoutRules.Adopted(const ALayout: TAtlasWelcomeLayout; const AIds: TArray<string>;
  const AWeight: TAtlasWelcomeWeight; out AAdded: TArray<string>): TAtlasWelcomeLayout;
begin
  Result := ALayout.Adopted(AIds, AWeight, AAdded);
end;

end.
