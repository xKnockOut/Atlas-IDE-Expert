/// <summary>Fehler, die ein Werkzeug dem KI-Assistenten meldet.</summary>
/// <remarks>
/// Der Host wirft ihn aus seinen Rückrufen (Projekt lädt noch), Mcp macht daraus die Antwort mit isError.</remarks>
unit Mcp.Contract.Errors;

interface

uses
  System.SysUtils;

type
  /// <summary>Fachlicher Fehler eines Werkzeugs; wird zu isError=true.</summary>
  EMcpToolError = class(Exception);

implementation

end.
