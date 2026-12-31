/// <summary>Prüfung von SDK und Bereitstellung (#2659) für die Shell, ohne laufenden Build.</summary>
/// <remarks>Dieselben Entscheidungen, die der Teilnehmer an den Compile-Ereignissen trifft
/// (Atlas.IDE.BuildPipeline.Pipeline.Internals.Delivery).</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Providers.Delivery;

interface

uses
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery;

type
  /// <summary>Setzt IAtlasDeliveryChecks mit den Entscheidungen des Features um.</summary>
  TAtlasDeliveryChecks = class(TInterfacedObject, IAtlasDeliveryChecks)
  public
    /// <inheritdoc/>
    function IsWindows(const APlatform: string): Boolean;
    /// <inheritdoc/>
    function NeedsSdk(const APlatform: string): Boolean;
    /// <inheritdoc/>
    function Evaluate(APart: TAtlasDeliveryPart; const AInput: TAtlasDeliveryInput): TAtlasDeliveryFindings;
  end;

implementation

uses
  Atlas.IDE.BuildPipeline.Pipeline.Internals.Delivery;

{ TAtlasDeliveryChecks }

function TAtlasDeliveryChecks.IsWindows(const APlatform: string): Boolean;
begin
  Result := TAtlasDelivery.IsWindows(APlatform);
end;

function TAtlasDeliveryChecks.NeedsSdk(const APlatform: string): Boolean;
begin
  Result := TAtlasDelivery.NeedsSdk(APlatform);
end;

function TAtlasDeliveryChecks.Evaluate(APart: TAtlasDeliveryPart; const AInput: TAtlasDeliveryInput):
  TAtlasDeliveryFindings;
begin
  Result := TAtlasDelivery.Evaluate(APart, AInput, TAtlasDelivery.FilesOnDisk());
end;


end.
