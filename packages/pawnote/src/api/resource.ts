import { RequestFN } from "../core/request-function.ts";
import { decodeResource } from "../decoders/resource.ts";
import { TabLocation, type Resource, type SessionHandle } from "../models/index.ts";
import { apiProperties } from "./private/api-properties.ts";

/**
 * Retrieve a specific resource by its ID.
 * @param session - The current session handle.
 * @param resourceID - The ID of the resource to retrieve.
 * @returns A promise that resolves to the resource.
 */
export const resource = async (session: SessionHandle, resourceID: string): Promise<Resource> => {
  const properties = apiProperties(session);

  const request = new RequestFN(session, "donneesContenusCDT", {
    [properties.signature]: { onglet: TabLocation.Resources },

    [properties.data]: {
      cahierDeTextes: { N: resourceID }
    }
  });

  const response = await request.send();

  const resource = response.data[properties.data].ListeCahierDeTextes.V[0];
  return decodeResource(resource, session);
};
