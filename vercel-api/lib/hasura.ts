const HASURA_ENDPOINT = process.env.NHOST_HASURA_ENDPOINT || "";
const ADMIN_SECRET = process.env.NHOST_ADMIN_SECRET || "";

interface GraphQLResponse<T> {
  data?: T;
  errors?: Array<{ message: string; extensions?: Record<string, unknown> }>;
}

async function executeGraphQL<T>(
  query: string,
  variables: Record<string, unknown> = {}
): Promise<T> {
  const response = await fetch(HASURA_ENDPOINT, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "x-hasura-admin-secret": ADMIN_SECRET,
    },
    body: JSON.stringify({ query, variables }),
  });

  if (!response.ok) {
    throw new Error(
      `Hasura request failed: ${response.status} ${response.statusText}`
    );
  }

  const json = (await response.json()) as GraphQLResponse<T>;

  if (json.errors && json.errors.length > 0) {
    const messages = json.errors.map((e) => e.message).join("; ");
    throw new Error(`GraphQL errors: ${messages}`);
  }

  if (!json.data) {
    throw new Error("No data returned from Hasura");
  }

  return json.data;
}

export const hasuraAdmin = {
  /**
   * Execute a GraphQL query with admin privileges.
   */
  async query<T>(
    query: string,
    variables: Record<string, unknown> = {}
  ): Promise<T> {
    return executeGraphQL<T>(query, variables);
  },

  /**
   * Execute a GraphQL mutation with admin privileges.
   */
  async mutate<T>(
    mutation: string,
    variables: Record<string, unknown> = {}
  ): Promise<T> {
    return executeGraphQL<T>(mutation, variables);
  },
};
