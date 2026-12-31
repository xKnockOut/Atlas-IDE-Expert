/// <summary>Umsetzung der Verträge für „Neu in Atlas“.</summary>
/// <remarks>
/// Reicht die Aufrufe der Shell (Atlas.IDE.Welcome.Page.Contract.News) an die Logik des Features weiter. Ohne
/// eigenen Zustand; die Aufrufe dürfen aus jedem Thread kommen, soweit der Vertrag nichts anderes sagt.</remarks>
unit Atlas.IDE.Welcome.Page.Providers.NewsRules;

interface

uses
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.News;

type
  /// <summary>Umsetzung von IAtlasWhatsNewRules.</summary>
  TAtlasWhatsNewRules = class(TInterfacedObject, IAtlasWhatsNewRules)
  public
    /// <inheritdoc/>
    function Parse(const AJson: string): TAtlasWhatsNewVersions;
    /// <inheritdoc/>
    function WithItems(const AVersions: TAtlasWhatsNewVersions; const AVersion: string;
      const AItems: TArray<TAtlasWhatsNewItem>): TAtlasWhatsNewVersions;
    /// <inheritdoc/>
    function ModeOf(const AValue: string): TAtlasWhatsNewMode;
    /// <inheritdoc/>
    function ModeName(AMode: TAtlasWhatsNewMode): string;
    /// <inheritdoc/>
    function ViewFor(AMode: TAtlasWhatsNewMode; const AVersions: TAtlasWhatsNewVersions; const ASeen,
      ACurrent: string): TAtlasWhatsNewView;
    /// <inheritdoc/>
    function VersionsFor(AView: TAtlasWhatsNewView; const AVersions: TAtlasWhatsNewVersions; const ASeen,
      ACurrent: string): TAtlasWhatsNewVersions;
    /// <inheritdoc/>
    function SeenAfterStart(const ASeen, ACurrent: string): string;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Internals.WhatsNew;

{ TAtlasWhatsNewRules }

function TAtlasWhatsNewRules.Parse(const AJson: string): TAtlasWhatsNewVersions;
begin
  Result := TAtlasWhatsNew.Parse(AJson);
end;

function TAtlasWhatsNewRules.WithItems(const AVersions: TAtlasWhatsNewVersions; const AVersion: string;
  const AItems: TArray<TAtlasWhatsNewItem>): TAtlasWhatsNewVersions;
begin
  Result := TAtlasWhatsNew.WithItems(AVersions, AVersion, AItems);
end;

function TAtlasWhatsNewRules.ModeOf(const AValue: string): TAtlasWhatsNewMode;
begin
  Result := TAtlasWhatsNew.ModeOf(AValue);
end;

function TAtlasWhatsNewRules.ModeName(AMode: TAtlasWhatsNewMode): string;
begin
  Result := TAtlasWhatsNew.ModeName(AMode);
end;

function TAtlasWhatsNewRules.ViewFor(AMode: TAtlasWhatsNewMode; const AVersions: TAtlasWhatsNewVersions; const ASeen,
  ACurrent: string): TAtlasWhatsNewView;
begin
  Result := TAtlasWhatsNew.ViewFor(AMode, AVersions, ASeen, ACurrent);
end;

function TAtlasWhatsNewRules.VersionsFor(AView: TAtlasWhatsNewView; const AVersions: TAtlasWhatsNewVersions;
  const ASeen, ACurrent: string): TAtlasWhatsNewVersions;
begin
  Result := TAtlasWhatsNew.VersionsFor(AView, AVersions, ASeen, ACurrent);
end;

function TAtlasWhatsNewRules.SeenAfterStart(const ASeen, ACurrent: string): string;
begin
  Result := TAtlasWhatsNew.SeenAfterStart(ASeen, ACurrent);
end;

end.
